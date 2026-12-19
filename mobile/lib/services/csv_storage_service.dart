import 'dart:io';
import 'dart:ui';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/wifi_scan_record.dart';

/// Result returned by [CsvStorageService.undoLastScan].
class UndoResult {
  const UndoResult({
    required this.removedCount,
    required this.removedScanId,
    required this.previousScanRecords,
    required this.totalScans,
    required this.totalRows,
  });

  static const UndoResult empty = UndoResult(
    removedCount: 0,
    removedScanId: null,
    previousScanRecords: <WifiScanRecord>[],
    totalScans: 0,
    totalRows: 0,
  );

  final int removedCount;
  final String? removedScanId;
  final List<WifiScanRecord> previousScanRecords;
  final int totalScans;
  final int totalRows;

  bool get didUndo => removedCount > 0 && removedScanId != null;
}

/// Snapshot of the most recent scan batch plus overall CSV counts.
class LatestScanSnapshot {
  const LatestScanSnapshot({
    required this.records,
    required this.lastScanId,
    required this.totalScans,
    required this.totalRows,
  });

  static const LatestScanSnapshot empty = LatestScanSnapshot(
    records: <WifiScanRecord>[],
    lastScanId: null,
    totalScans: 0,
    totalRows: 0,
  );

  /// Records belonging to [lastScanId], sorted strongest RSSI descending.
  final List<WifiScanRecord> records;
  final String? lastScanId;
  final int totalScans;
  final int totalRows;

  bool get hasScans => totalRows > 0 && lastScanId != null;

  ScanSummary get summary =>
      hasScans ? ScanSummary.fromRecords(records, scanId: lastScanId) : ScanSummary.empty;
}

/// Atomic local CSV storage for campus Wi-Fi scan records.
///
/// Accepts an injectable [File] so unit tests can run without platform channels.
class CsvStorageService {
  CsvStorageService({File? file, this.fileName = defaultFileName})
    // ignore: prefer_initializing_formals
    : _file = file;

  static const String defaultFileName = 'campus_wifi_scans.csv';

  final String fileName;
  File? _file;
  Future<void> _opChain = Future<void>.value();

  /// Opens the default CSV file in the app-private documents directory.
  static Future<CsvStorageService> open({
    String fileName = defaultFileName,
  }) async {
    final dir = await getApplicationDocumentsDirectory();
    final target = File('${dir.path}/$fileName');
    return CsvStorageService(file: target, fileName: fileName);
  }

  /// Resolves the backing [File], initializing via `path_provider` if omitted.
  Future<File> resolveFile() async {
    final existing = _file;
    if (existing != null) return existing;
    final dir = await getApplicationDocumentsDirectory();
    final resolved = File('${dir.path}/$fileName');
    _file = resolved;
    return resolved;
  }

  /// Serializes file operations so burst appends and undo cannot interleave.
  Future<T> _synchronized<T>(Future<T> Function() action) {
    final completer = _opChain.then((_) => action());
    _opChain = completer.then<void>((_) {}, onError: (_) {});
    return completer;
  }

  /// Ensures the CSV file exists and begins with the exact 11-column header row.
  Future<void> ensureHeader() => _synchronized(() async {
    final file = await resolveFile();
    if (!await file.exists() || await file.length() == 0) {
      await _writeAtomic(file, '${WifiScanRecord.csvHeaderLine}\n');
    }
  });

  /// Appends all [records] atomically, ensuring the exact header row exists first.
  /// Never writes empty rows when [records] is empty. Returns number of rows saved.
  Future<int> appendScan(List<WifiScanRecord> records) => _synchronized(() async {
    if (records.isEmpty) return 0;

    final file = await resolveFile();
    final buffer = StringBuffer();

    if (await file.exists() && await file.length() > 0) {
      final existing = await file.readAsString();
      if (existing.trim().isEmpty) {
        buffer.writeln(WifiScanRecord.csvHeaderLine);
      } else {
        buffer.write(existing);
        if (!existing.endsWith('\n')) {
          buffer.write('\n');
        }
      }
    } else {
      buffer.writeln(WifiScanRecord.csvHeaderLine);
    }

    for (final record in records) {
      buffer.writeln(record.toCsvRow());
    }

    await _writeAtomic(file, buffer.toString());
    return records.length;
  });

  /// Removes every row belonging to the latest `scan_id` while preserving
  /// the header row and all earlier scans verbatim.
  Future<UndoResult> undoLastScan() => _synchronized(() async {
    final file = await resolveFile();
    final allRecords = await _readDataRecords(file);
    if (allRecords.isEmpty) {
      return UndoResult.empty;
    }

    final targetScanId = allRecords.last.scanId;
    final kept = <WifiScanRecord>[];
    var removedCount = 0;
    for (final record in allRecords) {
      if (record.scanId == targetScanId) {
        removedCount++;
      } else {
        kept.add(record);
      }
    }

    final buffer = StringBuffer()..writeln(WifiScanRecord.csvHeaderLine);
    for (final record in kept) {
      buffer.writeln(record.toCsvRow());
    }
    await _writeAtomic(file, buffer.toString());

    final snapshot = _buildSnapshot(kept);
    return UndoResult(
      removedCount: removedCount,
      removedScanId: targetScanId,
      previousScanRecords: snapshot.records,
      totalScans: snapshot.totalScans,
      totalRows: snapshot.totalRows,
    );
  });

  /// Loads the latest `scan_id`'s rows (sorted strongest RSSI first) and totals.
  Future<LatestScanSnapshot> loadLatestScan() => _synchronized(() async {
    final file = await resolveFile();
    final allRecords = await _readDataRecords(file);
    return _buildSnapshot(allRecords);
  });

  /// Loads all saved rows matching any `scan_id` in [scanIds].
  Future<List<WifiScanRecord>> loadRecordsForScanIds(Set<String> scanIds) =>
      _synchronized(() async {
        if (scanIds.isEmpty) return const <WifiScanRecord>[];
        final file = await resolveFile();
        final allRecords = await _readDataRecords(file);
        return allRecords
            .where((r) => scanIds.contains(r.scanId))
            .toList(growable: false);
      });

  /// Returns the backing CSV [File] if it exists and has at least one data row.
  Future<File?> exportFile() => _synchronized(() async {
    final file = await resolveFile();
    final allRecords = await _readDataRecords(file);
    if (allRecords.isEmpty) return null;
    return file;
  });

  /// Opens the native share sheet for the CSV file (`text/csv`).
  /// Returns `null` when no scans exist yet.
  Future<ShareResult?> shareCsv({
    String? subject,
    Rect? sharePositionOrigin,
  }) async {
    final file = await exportFile();
    if (file == null) return null;
    return SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(file.path, mimeType: 'text/csv')],
        subject: subject,
        sharePositionOrigin: sharePositionOrigin,
      ),
    );
  }

  Future<List<WifiScanRecord>> _readDataRecords(File file) async {
    if (!await file.exists()) return const <WifiScanRecord>[];
    final content = await file.readAsString();
    if (content.trim().isEmpty) return const <WifiScanRecord>[];

    final rows = WifiScanRecord.parseCsvRecords(content);
    if (rows.isEmpty) return const <WifiScanRecord>[];

    final startIndex = _isHeaderRow(rows.first) ? 1 : 0;
    final parsed = <WifiScanRecord>[];
    for (var i = startIndex; i < rows.length; i++) {
      parsed.add(WifiScanRecord.fromCsvFields(rows[i]));
    }
    return parsed;
  }

  bool _isHeaderRow(List<String> row) {
    if (row.length != WifiScanRecord.csvHeaders.length) return false;
    for (var i = 0; i < row.length; i++) {
      if (row[i].trim() != WifiScanRecord.csvHeaders[i]) return false;
    }
    return true;
  }

  LatestScanSnapshot _buildSnapshot(List<WifiScanRecord> allRecords) {
    if (allRecords.isEmpty) return LatestScanSnapshot.empty;

    final lastScanId = allRecords.last.scanId;
    final distinctScanIds = <String>{};
    final latest = <WifiScanRecord>[];
    for (final record in allRecords) {
      distinctScanIds.add(record.scanId);
      if (record.scanId == lastScanId) {
        latest.add(record);
      }
    }

    return LatestScanSnapshot(
      records: List<WifiScanRecord>.unmodifiable(
        WifiScanRecord.sortByRssiDesc(latest),
      ),
      lastScanId: lastScanId,
      totalScans: distinctScanIds.length,
      totalRows: allRecords.length,
    );
  }

  Future<void> _writeAtomic(File target, String content) async {
    await target.parent.create(recursive: true);
    final temp = File('${target.path}.tmp');
    await temp.writeAsString(content, flush: true);
    await temp.rename(target.path);
  }
}
