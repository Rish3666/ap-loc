/// Single detected AP observation written as one CSV row.
class WifiScanRecord {
  const WifiScanRecord({
    required this.scanId,
    required this.timestampMs,
    required this.deviceModel,
    required this.building,
    required this.floor,
    required this.room,
    required this.spot,
    required this.ssid,
    required this.bssid,
    required this.rssiDbm,
    required this.freqMhz,
  });

  /// Exact 11-column CSV header contract.
  static const List<String> csvHeaders = <String>[
    'scan_id',
    'timestamp_ms',
    'device_model',
    'building',
    'floor',
    'room',
    'spot',
    'ssid',
    'bssid',
    'rssi_dbm',
    'freq_mhz',
  ];

  /// Serialized header line (no trailing newline).
  static const String csvHeaderLine =
      'scan_id,timestamp_ms,device_model,building,floor,room,spot,ssid,bssid,rssi_dbm,freq_mhz';

  /// Optional quick-label spot options from `.planning/SPEC.md`.
  static const List<String> spotOptions = <String>['center', 'door', 'corner'];

  final String scanId;
  final int timestampMs;
  final String deviceModel;
  final String building;
  final String floor;
  final String room;
  final String spot;
  final String ssid;
  final String bssid;
  final int rssiDbm;
  final int freqMhz;

  /// UI display name for the SSID, substituting `(hidden)` when blank.
  String get displaySsid => ssid.isEmpty ? '(hidden)' : ssid;

  /// Human-readable Wi-Fi band label derived from [freqMhz].
  String get bandLabel => formatBandLabel(freqMhz);

  /// Compact Wi-Fi band label derived from [freqMhz].
  String get shortBandLabel => formatShortBandLabel(freqMhz);

  /// True when [freqMhz] falls inside the 5 GHz band (`5000–5924 MHz`).
  bool get is5Ghz => freqMhz >= 5000 && freqMhz < 5925;

  /// First 3 octets of [bssid] in uppercase colon format (e.g. `A4:2B:8C`).
  String get bssidPrefix {
    final normalized = bssid.trim().toUpperCase();
    final parts = normalized.split(':');
    if (parts.length >= 3) {
      return '${parts[0]}:${parts[1]}:${parts[2]}';
    }
    return normalized;
  }

  /// Ordered raw string values matching [csvHeaders].
  List<String> toFields() => <String>[
    scanId,
    timestampMs.toString(),
    deviceModel,
    building,
    floor,
    room,
    spot,
    ssid,
    bssid,
    rssiDbm.toString(),
    freqMhz.toString(),
  ];

  /// RFC-4180 CSV row string (no trailing newline).
  String toCsvRow() => toFields().map(escapeCsvField).join(',');

  /// Returns `2.4 GHz`, `5 GHz`, `6 GHz`, or `? GHz`.
  static String formatBandLabel(int freqMhz) {
    if (freqMhz >= 2400 && freqMhz < 2500) return '2.4 GHz';
    if (freqMhz >= 5000 && freqMhz < 5925) return '5 GHz';
    if (freqMhz >= 5925 && freqMhz <= 7125) return '6 GHz';
    return '? GHz';
  }

  /// Returns `2.4G`, `5G`, `6G`, or `?G`.
  static String formatShortBandLabel(int freqMhz) {
    if (freqMhz >= 2400 && freqMhz < 2500) return '2.4G';
    if (freqMhz >= 5000 && freqMhz < 5925) return '5G';
    if (freqMhz >= 5925 && freqMhz <= 7125) return '6G';
    return '?G';
  }

  /// Escapes a single field according to RFC 4180.
  static String escapeCsvField(String value) {
    final needsQuoting =
        value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    if (!needsQuoting) return value;
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }

  /// Parses a single RFC-4180 CSV line into field strings.
  static List<String> parseCsvLine(String line) {
    final records = parseCsvRecords(line);
    if (records.isEmpty) return const <String>[];
    return records.first;
  }

  /// Parses full RFC-4180 CSV content into a list of records (field lists).
  /// Correctly handles quoted fields containing commas, doubled quotes, and newlines.
  static List<List<String>> parseCsvRecords(String content) {
    if (content.isEmpty) return const <List<String>>[];

    final rows = <List<String>>[];
    var currentRow = <String>[];
    final field = StringBuffer();
    var inQuotes = false;
    var fieldStartedQuoted = false;
    var rowHasContent = false;

    void finishField() {
      currentRow.add(field.toString());
      field.clear();
      fieldStartedQuoted = false;
    }

    void finishRow() {
      if (rowHasContent || currentRow.isNotEmpty || field.isNotEmpty) {
        finishField();
        // Skip completely empty blank lines (single empty field).
        if (!(currentRow.length == 1 && currentRow.first.isEmpty)) {
          rows.add(currentRow);
        }
      }
      currentRow = <String>[];
      rowHasContent = false;
    }

    var i = 0;
    while (i < content.length) {
      final ch = content[i];

      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < content.length && content[i + 1] == '"') {
            field.write('"');
            i += 2;
            continue;
          }
          inQuotes = false;
          i++;
          continue;
        }
        field.write(ch);
        i++;
        continue;
      }

      if (ch == '"' && field.isEmpty && !fieldStartedQuoted) {
        inQuotes = true;
        fieldStartedQuoted = true;
        rowHasContent = true;
        i++;
        continue;
      }

      if (ch == ',') {
        rowHasContent = true;
        finishField();
        i++;
        continue;
      }

      if (ch == '\r') {
        finishRow();
        if (i + 1 < content.length && content[i + 1] == '\n') {
          i += 2;
        } else {
          i++;
        }
        continue;
      }

      if (ch == '\n') {
        finishRow();
        i++;
        continue;
      }

      rowHasContent = true;
      field.write(ch);
      i++;
    }

    if (inQuotes) {
      throw const FormatException('Unterminated quoted CSV field.');
    }

    if (rowHasContent || currentRow.isNotEmpty || field.isNotEmpty) {
      finishRow();
    }

    return rows;
  }

  /// Constructs a [WifiScanRecord] from an 11-element parsed field list.
  static WifiScanRecord fromCsvFields(List<String> fields) {
    if (fields.length != csvHeaders.length) {
      throw FormatException(
        'Expected ${csvHeaders.length} CSV columns, got ${fields.length}.',
      );
    }
    return WifiScanRecord(
      scanId: fields[0],
      timestampMs: int.parse(fields[1]),
      deviceModel: fields[2],
      building: fields[3],
      floor: fields[4],
      room: fields[5],
      spot: fields[6],
      ssid: fields[7],
      bssid: fields[8],
      rssiDbm: int.parse(fields[9]),
      freqMhz: int.parse(fields[10]),
    );
  }

  /// Parses a single RFC-4180 CSV row string into a [WifiScanRecord].
  static WifiScanRecord fromCsvRow(String row) {
    final fields = parseCsvLine(row);
    return fromCsvFields(fields);
  }

  /// Returns a new list sorted by RSSI descending (strongest first),
  /// tie-broken by uppercase BSSID ascending for deterministic rendering.
  static List<WifiScanRecord> sortByRssiDesc(List<WifiScanRecord> records) {
    final sorted = List<WifiScanRecord>.from(records);
    sorted.sort((a, b) {
      final byRssi = b.rssiDbm.compareTo(a.rssiDbm);
      if (byRssi != 0) return byRssi;
      return a.bssid.toUpperCase().compareTo(b.bssid.toUpperCase());
    });
    return sorted;
  }

  /// Returns the strongest record in the 5 GHz band (`5000 <= freqMhz < 5925`),
  /// or `null` if none are present.
  static WifiScanRecord? selectStrongest5Ghz(List<WifiScanRecord> records) {
    WifiScanRecord? best;
    for (final record in records) {
      if (!record.is5Ghz) continue;
      if (best == null || record.rssiDbm > best.rssiDbm) {
        best = record;
      }
    }
    return best;
  }

  /// Returns the strongest record across all detected bands, or `null` if empty.
  static WifiScanRecord? selectStrongestAny(List<WifiScanRecord> records) {
    WifiScanRecord? best;
    for (final record in records) {
      if (best == null || record.rssiDbm > best.rssiDbm) {
        best = record;
      }
    }
    return best;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WifiScanRecord &&
          runtimeType == other.runtimeType &&
          scanId == other.scanId &&
          timestampMs == other.timestampMs &&
          deviceModel == other.deviceModel &&
          building == other.building &&
          floor == other.floor &&
          room == other.room &&
          spot == other.spot &&
          ssid == other.ssid &&
          bssid == other.bssid &&
          rssiDbm == other.rssiDbm &&
          freqMhz == other.freqMhz;

  @override
  int get hashCode => Object.hash(
    scanId,
    timestampMs,
    deviceModel,
    building,
    floor,
    room,
    spot,
    ssid,
    bssid,
    rssiDbm,
    freqMhz,
  );
}

/// Compact summary of one scan batch for post-scan UI readouts.
class ScanSummary {
  const ScanSummary({
    required this.scanId,
    required this.savedCount,
    required this.strongest5Ghz,
    required this.strongestAny,
    required this.records,
  });

  factory ScanSummary.fromRecords(
    List<WifiScanRecord> records, {
    String? scanId,
  }) {
    final sorted = WifiScanRecord.sortByRssiDesc(records);
    final resolvedScanId =
        scanId ?? (sorted.isNotEmpty ? sorted.first.scanId : '');
    return ScanSummary(
      scanId: resolvedScanId,
      savedCount: sorted.length,
      strongest5Ghz: WifiScanRecord.selectStrongest5Ghz(sorted),
      strongestAny: WifiScanRecord.selectStrongestAny(sorted),
      records: List<WifiScanRecord>.unmodifiable(sorted),
    );
  }

  static const ScanSummary empty = ScanSummary(
    scanId: '',
    savedCount: 0,
    strongest5Ghz: null,
    strongestAny: null,
    records: <WifiScanRecord>[],
  );

  final String scanId;
  final int savedCount;
  final WifiScanRecord? strongest5Ghz;
  final WifiScanRecord? strongestAny;
  final List<WifiScanRecord> records;

  /// Exact compact readout string from `.planning/UI-SPEC.md`:
  /// - `0 APs found` when empty
  /// - `{n} saved · 5 GHz {AA:BB:CC} · {rssi} dBm` when a 5 GHz AP is present
  /// - `{n} saved · {band} {AA:BB:CC} · {rssi} dBm` fallback otherwise
  String formatReadout() {
    if (savedCount == 0 || strongestAny == null) {
      return '0 APs found';
    }
    final featured = strongest5Ghz ?? strongestAny!;
    return '$savedCount saved · ${featured.bandLabel} ${featured.bssidPrefix} · ${featured.rssiDbm} dBm';
  }
}
