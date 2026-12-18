import 'dart:io';

import 'package:campus_mapper/models/wifi_scan_record.dart';
import 'package:campus_mapper/services/csv_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

WifiScanRecord _record({
  required String scanId,
  required String bssid,
  required int rssiDbm,
  int freqMhz = 5180,
  String ssid = 'CampusWiFi',
  String room = '204',
  String deviceModel = 'Pixel 8',
  int timestampMs = 1700000000000,
}) {
  return WifiScanRecord(
    scanId: scanId,
    timestampMs: timestampMs,
    deviceModel: deviceModel,
    building: 'ENG',
    floor: '2',
    room: room,
    spot: 'center',
    ssid: ssid,
    bssid: bssid,
    rssiDbm: rssiDbm,
    freqMhz: freqMhz,
  );
}

void main() {
  late Directory tempDir;
  late File csvFile;
  late CsvStorageService storage;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('campus_mapper_csv_test_');
    csvFile = File('${tempDir.path}/campus_wifi_scans.csv');
    storage = CsvStorageService(file: csvFile);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('creates exact header on first write and preserves order', () async {
    final saved = await storage.appendScan(<WifiScanRecord>[
      _record(scanId: 's_1', bssid: 'AA:BB:CC:00:00:01', rssiDbm: -64),
      _record(scanId: 's_1', bssid: 'AA:BB:CC:00:00:02', rssiDbm: -52),
    ]);

    expect(saved, 2);
    expect(await csvFile.exists(), isTrue);

    final lines = (await csvFile.readAsString()).trimRight().split('\n');
    expect(lines.length, 3);
    expect(lines.first, WifiScanRecord.csvHeaderLine);
  });

  test('appendScan with empty list returns 0 and appends nothing to existing or missing file', () async {
    final saved = await storage.appendScan(const <WifiScanRecord>[]);
    expect(saved, 0);
    expect(await csvFile.exists(), isFalse);

    await storage.appendScan(<WifiScanRecord>[
      _record(scanId: 's_1', bssid: 'AA:BB:CC:00:00:01', rssiDbm: -55),
    ]);
    final before = await csvFile.readAsString();
    final savedAfter = await storage.appendScan(const <WifiScanRecord>[]);
    expect(savedAfter, 0);
    expect(await csvFile.readAsString(), before);
  });

  test('persists ALL APs including very weak signals without dropping rows', () async {
    final records = <WifiScanRecord>[
      _record(scanId: 's_weak', bssid: 'AA:00:00:00:00:01', rssiDbm: -30),
      _record(scanId: 's_weak', bssid: 'AA:00:00:00:00:02', rssiDbm: -75),
      _record(scanId: 's_weak', bssid: 'AA:00:00:00:00:03', rssiDbm: -88),
      _record(scanId: 's_weak', bssid: 'AA:00:00:00:00:04', rssiDbm: -95),
      _record(scanId: 's_weak', bssid: 'AA:00:00:00:00:05', rssiDbm: -102),
    ];

    final saved = await storage.appendScan(records);
    expect(saved, 5);

    final snapshot = await storage.loadLatestScan();
    expect(snapshot.totalRows, 5);
    expect(snapshot.totalScans, 1);
    expect(
      snapshot.records.map((r) => r.rssiDbm).toList(),
      <int>[-30, -75, -88, -95, -102],
    );
    expect(snapshot.records.every((r) => r.scanId == 's_weak'), isTrue);
  });

  test('appends multiple scans sequentially and preserves earlier rows', () async {
    await storage.appendScan(<WifiScanRecord>[
      _record(scanId: 's_1', bssid: '11:11:11:11:11:01', rssiDbm: -70),
    ]);
    await storage.appendScan(<WifiScanRecord>[
      _record(scanId: 's_2', bssid: '22:22:22:22:22:01', rssiDbm: -58),
      _record(scanId: 's_2', bssid: '22:22:22:22:22:02', rssiDbm: -49),
    ]);

    final raw = await csvFile.readAsString();
    final rows = WifiScanRecord.parseCsvRecords(raw);
    expect(rows.length, 4);
    expect(rows.first, WifiScanRecord.csvHeaders);
    expect(WifiScanRecord.fromCsvFields(rows[1]).scanId, 's_1');
    expect(WifiScanRecord.fromCsvFields(rows[2]).scanId, 's_2');
    expect(WifiScanRecord.fromCsvFields(rows[3]).scanId, 's_2');
  });

  test('undoLastScan removes all rows for latest scan_id and restores previous scan', () async {
    await storage.appendScan(<WifiScanRecord>[
      _record(scanId: 's_1', bssid: '11:11:11:11:11:01', rssiDbm: -72),
      _record(scanId: 's_1', bssid: '11:11:11:11:11:02', rssiDbm: -55),
    ]);
    await storage.appendScan(<WifiScanRecord>[
      _record(scanId: 's_2', bssid: '22:22:22:22:22:01', rssiDbm: -60),
      _record(scanId: 's_2', bssid: '22:22:22:22:22:02', rssiDbm: -65),
      _record(scanId: 's_2', bssid: '22:22:22:22:22:03', rssiDbm: -80),
    ]);

    final undo = await storage.undoLastScan();
    expect(undo.didUndo, isTrue);
    expect(undo.removedScanId, 's_2');
    expect(undo.removedCount, 3);
    expect(undo.totalScans, 1);
    expect(undo.totalRows, 2);
    expect(
      undo.previousScanRecords.map((r) => r.rssiDbm).toList(),
      <int>[-55, -72],
    );

    final lines = (await csvFile.readAsString()).trimRight().split('\n');
    expect(lines.length, 3);
    expect(lines.first, WifiScanRecord.csvHeaderLine);

    final secondUndo = await storage.undoLastScan();
    expect(secondUndo.didUndo, isTrue);
    expect(secondUndo.removedScanId, 's_1');
    expect(secondUndo.removedCount, 2);
    expect(secondUndo.totalScans, 0);
    expect(secondUndo.totalRows, 0);
    expect(secondUndo.previousScanRecords, isEmpty);

    final afterEmptyLines = (await csvFile.readAsString()).trimRight().split('\n');
    expect(afterEmptyLines, <String>[WifiScanRecord.csvHeaderLine]);
  });

  test('undoLastScan on missing, empty, or header-only file returns didUndo == false', () async {
    final missingResult = await storage.undoLastScan();
    expect(missingResult.didUndo, isFalse);
    expect(missingResult.removedCount, 0);

    await csvFile.writeAsString('   \n');
    final emptyResult = await storage.undoLastScan();
    expect(emptyResult.didUndo, isFalse);

    await storage.ensureHeader();
    final headerOnlyResult = await storage.undoLastScan();
    expect(headerOnlyResult.didUndo, isFalse);
    expect(headerOnlyResult.totalScans, 0);
    expect(headerOnlyResult.totalRows, 0);
  });

  test('loadLatestScan sorts descending by RSSI and reports accurate totals', () async {
    final empty = await storage.loadLatestScan();
    expect(empty.hasScans, isFalse);
    expect(empty.totalScans, 0);
    expect(empty.totalRows, 0);

    await storage.appendScan(<WifiScanRecord>[
      _record(scanId: 's_1', bssid: '11:11:11:11:11:01', rssiDbm: -66),
    ]);
    await storage.appendScan(<WifiScanRecord>[
      _record(scanId: 's_2', bssid: '22:22:22:22:22:01', rssiDbm: -77),
      _record(scanId: 's_2', bssid: '22:22:22:22:22:02', rssiDbm: -48),
      _record(scanId: 's_2', bssid: '22:22:22:22:22:03', rssiDbm: -62),
    ]);

    final snapshot = await storage.loadLatestScan();
    expect(snapshot.hasScans, isTrue);
    expect(snapshot.lastScanId, 's_2');
    expect(snapshot.totalScans, 2);
    expect(snapshot.totalRows, 4);
    expect(
      snapshot.records.map((r) => r.rssiDbm).toList(),
      <int>[-48, -62, -77],
    );
    expect(
      snapshot.summary.formatReadout(),
      '3 saved · 5 GHz 22:22:22 · -48 dBm',
    );
  });

  test('exportFile returns null when empty and File when rows exist', () async {
    expect(await storage.exportFile(), isNull);

    await storage.ensureHeader();
    expect(await storage.exportFile(), isNull);

    await storage.appendScan(<WifiScanRecord>[
      _record(scanId: 's_1', bssid: 'AA:AA:AA:AA:AA:01', rssiDbm: -50),
    ]);

    final exported = await storage.exportFile();
    expect(exported, isNotNull);
    expect(exported!.path, csvFile.path);
    expect(await exported.exists(), isTrue);
  });

  test('preserves commas, quotes, newlines, unicode, and hidden SSID across append + undo + reload', () async {
    final special1 = _record(
      scanId: 's_1',
      bssid: 'AA:00:00:00:00:01',
      rssiDbm: -54,
      ssid: 'Lab, "5G"\nNorth · 東京',
      room: '204, "Annex" É',
      deviceModel: 'Maker, "One"',
    );
    final hidden1 = _record(
      scanId: 's_1',
      bssid: 'AA:00:00:00:00:02',
      rssiDbm: -67,
      ssid: '',
    );
    final scan2 = _record(
      scanId: 's_2',
      bssid: 'BB:00:00:00:00:01',
      rssiDbm: -60,
      ssid: 'Delete, "Me"',
    );

    await storage.appendScan(<WifiScanRecord>[special1, hidden1]);
    await storage.appendScan(<WifiScanRecord>[scan2]);

    final undo = await storage.undoLastScan();
    expect(undo.didUndo, isTrue);
    expect(undo.removedScanId, 's_2');

    final reloaded = await storage.loadLatestScan();
    expect(reloaded.totalScans, 1);
    expect(reloaded.totalRows, 2);
    expect(reloaded.records[0], special1);
    expect(reloaded.records[1], hidden1);
  });

  test('serializes concurrent appendScan calls without losing rows', () async {
    await Future.wait(<Future<int>>[
      storage.appendScan(<WifiScanRecord>[
        _record(scanId: 's_1', bssid: '11:00:00:00:00:01', rssiDbm: -50),
      ]),
      storage.appendScan(<WifiScanRecord>[
        _record(scanId: 's_2', bssid: '22:00:00:00:00:01', rssiDbm: -55),
      ]),
      storage.appendScan(<WifiScanRecord>[
        _record(scanId: 's_3', bssid: '33:00:00:00:00:01', rssiDbm: -60),
      ]),
    ]);

    final snapshot = await storage.loadLatestScan();
    expect(snapshot.totalScans, 3);
    expect(snapshot.totalRows, 3);
  });
}
