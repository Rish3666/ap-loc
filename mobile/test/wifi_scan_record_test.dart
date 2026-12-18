import 'package:campus_mapper/models/wifi_scan_record.dart';
import 'package:campus_mapper/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';

WifiScanRecord _makeRecord({
  String scanId = 's_1',
  int timestampMs = 1700000000000,
  String deviceModel = 'Pixel 8',
  String building = 'ENG',
  String floor = '2',
  String room = '204',
  String spot = 'center',
  String ssid = 'CampusWiFi',
  String bssid = 'a4:2b:8c:11:22:33',
  int rssiDbm = -62,
  int freqMhz = 5180,
}) {
  return WifiScanRecord(
    scanId: scanId,
    timestampMs: timestampMs,
    deviceModel: deviceModel,
    building: building,
    floor: floor,
    room: room,
    spot: spot,
    ssid: ssid,
    bssid: bssid,
    rssiDbm: rssiDbm,
    freqMhz: freqMhz,
  );
}

void main() {
  group('WifiScanRecord CSV schema', () {
    test('defines exact 11 CSV headers in order', () {
      const expected = <String>[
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
      expect(WifiScanRecord.csvHeaders, expected);
      expect(WifiScanRecord.csvHeaderLine, expected.join(','));
      expect(WifiScanRecord.csvHeaders.length, 11);
    });

    test('round-trips standard record through CSV row', () {
      final original = _makeRecord();
      final row = original.toCsvRow();
      final parsed = WifiScanRecord.fromCsvRow(row);
      expect(parsed, original);
    });

    test(
      'RFC-4180 escapes and round-trips commas, quotes, newlines, unicode, and hidden SSID',
      () {
        final original = _makeRecord(
          deviceModel: 'Acme, "Pro" 5',
          room: 'Lab "B",\nNorth Wing',
          ssid: '',
        );
        final withComplexSsid = _makeRecord(
          scanId: 's_2',
          deviceModel: 'Vendor, "Model"\r\nX',
          room: 'Rm 301, "West"',
          ssid: 'Cafe, "Free"\nWi-Fi',
          spot: '',
        );
        final withUnicode = _makeRecord(
          scanId: 's_3',
          deviceModel: 'Pixel 日本',
          building: 'Bâtiment É',
          room: 'Raum Ü-42',
          ssid: 'Café_東京_"WiFi",5G',
          spot: 'corner',
        );

        final csv = <String>[
          WifiScanRecord.csvHeaderLine,
          original.toCsvRow(),
          withComplexSsid.toCsvRow(),
          withUnicode.toCsvRow(),
        ].join('\n');

        final rows = WifiScanRecord.parseCsvRecords(csv);
        expect(rows.length, 4);
        expect(rows.first, WifiScanRecord.csvHeaders);

        final parsed1 = WifiScanRecord.fromCsvFields(rows[1]);
        final parsed2 = WifiScanRecord.fromCsvFields(rows[2]);
        final parsed3 = WifiScanRecord.fromCsvFields(rows[3]);

        expect(parsed1, original);
        expect(parsed1.ssid, isEmpty);
        expect(parsed1.displaySsid, '(hidden)');

        expect(parsed2, withComplexSsid);
        expect(parsed2.ssid, 'Cafe, "Free"\nWi-Fi');
        expect(parsed2.displaySsid, 'Cafe, "Free"\nWi-Fi');

        expect(parsed3, withUnicode);
        expect(parsed3.ssid, 'Café_東京_"WiFi",5G');
        expect(parsed3.building, 'Bâtiment É');
        expect(parsed3.room, 'Raum Ü-42');
      },
    );

    test('parseCsvRecords handles CRLF and skips blank lines', () {
      final r1 = _makeRecord(scanId: 's_1');
      final r2 = _makeRecord(scanId: 's_2', ssid: 'Net2');
      final csv = '${WifiScanRecord.csvHeaderLine}\r\n\r\n${r1.toCsvRow()}\r\n${r2.toCsvRow()}\r\n';
      final rows = WifiScanRecord.parseCsvRecords(csv);
      expect(rows.length, 3);
      expect(WifiScanRecord.fromCsvFields(rows[1]), r1);
      expect(WifiScanRecord.fromCsvFields(rows[2]), r2);
    });

    test('throws FormatException for unterminated quote or wrong column count', () {
      expect(
        () => WifiScanRecord.parseCsvRecords('a,"unterminated'),
        throwsFormatException,
      );
      expect(
        () => WifiScanRecord.fromCsvFields(const <String>['only', 'two']),
        throwsFormatException,
      );
    });

    test('escapeCsvField leaves plain values untouched and quotes special chars', () {
      expect(WifiScanRecord.escapeCsvField('CampusNet'), 'CampusNet');
      expect(WifiScanRecord.escapeCsvField('A,B'), '"A,B"');
      expect(WifiScanRecord.escapeCsvField('Say "Hi"'), '"Say ""Hi"""');
      expect(WifiScanRecord.escapeCsvField('Line1\nLine2'), '"Line1\nLine2"');
      expect(WifiScanRecord.escapeCsvField('Line1\rLine2'), '"Line1\rLine2"');
    });
  });

  group('Band classification and BSSID prefix', () {
    test('classifies 2.4 GHz, 5 GHz, 6 GHz, and unknown frequencies', () {
      expect(_makeRecord(freqMhz: 2399).bandLabel, '? GHz');
      expect(_makeRecord(freqMhz: 2400).bandLabel, '2.4 GHz');
      expect(_makeRecord(freqMhz: 2412).bandLabel, '2.4 GHz');
      expect(_makeRecord(freqMhz: 2484).bandLabel, '2.4 GHz');
      expect(_makeRecord(freqMhz: 2499).bandLabel, '2.4 GHz');
      expect(_makeRecord(freqMhz: 2500).bandLabel, '? GHz');
      expect(_makeRecord(freqMhz: 2412).shortBandLabel, '2.4G');
      expect(_makeRecord(freqMhz: 2412).is5Ghz, isFalse);

      expect(_makeRecord(freqMhz: 4999).bandLabel, '? GHz');
      expect(_makeRecord(freqMhz: 4999).is5Ghz, isFalse);
      expect(_makeRecord(freqMhz: 5000).bandLabel, '5 GHz');
      expect(_makeRecord(freqMhz: 5000).is5Ghz, isTrue);
      expect(_makeRecord(freqMhz: 5180).bandLabel, '5 GHz');
      expect(_makeRecord(freqMhz: 5924).bandLabel, '5 GHz');
      expect(_makeRecord(freqMhz: 5180).shortBandLabel, '5G');
      expect(_makeRecord(freqMhz: 5180).is5Ghz, isTrue);

      expect(_makeRecord(freqMhz: 5925).bandLabel, '6 GHz');
      expect(_makeRecord(freqMhz: 6155).bandLabel, '6 GHz');
      expect(_makeRecord(freqMhz: 7125).bandLabel, '6 GHz');
      expect(_makeRecord(freqMhz: 6155).shortBandLabel, '6G');
      expect(_makeRecord(freqMhz: 5925).is5Ghz, isFalse);

      expect(_makeRecord(freqMhz: 0).bandLabel, '? GHz');
      expect(_makeRecord(freqMhz: 900).shortBandLabel, '?G');
      expect(_makeRecord(freqMhz: 7126).bandLabel, '? GHz');
    });

    test('formats bssidPrefix as uppercase 3 octets', () {
      expect(_makeRecord(bssid: 'a4:2b:8c:dd:ee:ff').bssidPrefix, 'A4:2B:8C');
      expect(_makeRecord(bssid: '  01:ab:cd:ef:00:11  ').bssidPrefix, '01:AB:CD');
      expect(_makeRecord(bssid: 'aa:bb').bssidPrefix, 'AA:BB');
      expect(_makeRecord(bssid: '').bssidPrefix, '');
    });
  });

  group('Sorting and strongest AP selection', () {
    test('selectStrongest5Ghz ignores stronger 2.4/6 GHz APs and picks best 5 GHz', () {
      final records = <WifiScanRecord>[
        _makeRecord(bssid: '11:11:11:11:11:11', freqMhz: 2437, rssiDbm: -35),
        _makeRecord(bssid: '22:22:22:22:22:22', freqMhz: 5200, rssiDbm: -68),
        _makeRecord(bssid: '33:33:33:33:33:33', freqMhz: 5745, rssiDbm: -54),
        _makeRecord(bssid: '44:44:44:44:44:44', freqMhz: 6155, rssiDbm: -30),
      ];
      final strongest5 = WifiScanRecord.selectStrongest5Ghz(records);
      expect(strongest5?.bssid, '33:33:33:33:33:33');
      expect(strongest5?.rssiDbm, -54);

      final strongestAny = WifiScanRecord.selectStrongestAny(records);
      expect(strongestAny?.bssid, '44:44:44:44:44:44');
    });

    test('selectStrongest5Ghz returns null when no 5 GHz APs exist', () {
      final only24 = <WifiScanRecord>[
        _makeRecord(bssid: '11:11:11:11:11:11', freqMhz: 2412, rssiDbm: -50),
        _makeRecord(bssid: '22:22:22:22:22:22', freqMhz: 6155, rssiDbm: -45),
      ];
      expect(WifiScanRecord.selectStrongest5Ghz(only24), isNull);
      expect(WifiScanRecord.selectStrongest5Ghz(const <WifiScanRecord>[]), isNull);
      expect(WifiScanRecord.selectStrongestAny(const <WifiScanRecord>[]), isNull);
    });

    test('sortByRssiDesc orders strongest first with BSSID tie-break without mutating', () {
      final input = <WifiScanRecord>[
        _makeRecord(bssid: 'cc:00:00:00:00:00', rssiDbm: -70),
        _makeRecord(bssid: 'bb:00:00:00:00:00', rssiDbm: -55),
        _makeRecord(bssid: 'aa:00:00:00:00:00', rssiDbm: -55),
        _makeRecord(bssid: 'dd:00:00:00:00:00', rssiDbm: -80),
      ];
      final sorted = WifiScanRecord.sortByRssiDesc(input);
      expect(sorted.map((r) => r.bssid).toList(), <String>[
        'aa:00:00:00:00:00',
        'bb:00:00:00:00:00',
        'cc:00:00:00:00:00',
        'dd:00:00:00:00:00',
      ]);
      // Input order preserved.
      expect(input.first.bssid, 'cc:00:00:00:00:00');
    });
  });

  group('ScanSummary.formatReadout()', () {
    test('formats zero APs found', () {
      expect(ScanSummary.empty.formatReadout(), '0 APs found');
      expect(
        ScanSummary.fromRecords(const <WifiScanRecord>[]).formatReadout(),
        '0 APs found',
      );
    });

    test('prefers strongest 5 GHz AP when present', () {
      final summary = ScanSummary.fromRecords(<WifiScanRecord>[
        _makeRecord(bssid: '11:22:33:44:55:66', freqMhz: 2412, rssiDbm: -40),
        _makeRecord(bssid: 'a4:2b:8c:11:22:33', freqMhz: 5180, rssiDbm: -58),
        _makeRecord(bssid: 'b4:2b:8c:11:22:33', freqMhz: 5500, rssiDbm: -72),
      ]);
      expect(summary.formatReadout(), '3 saved · 5 GHz A4:2B:8C · -58 dBm');
    });

    test('falls back to strongest 2.4 GHz AP when no 5 GHz AP exists', () {
      final summary = ScanSummary.fromRecords(<WifiScanRecord>[
        _makeRecord(bssid: 'de:ad:be:ef:00:01', freqMhz: 2412, rssiDbm: -61),
        _makeRecord(bssid: 'aa:bb:cc:dd:ee:02', freqMhz: 2462, rssiDbm: -79),
      ]);
      expect(summary.formatReadout(), '2 saved · 2.4 GHz DE:AD:BE · -61 dBm');
    });

    test('falls back to strongest 6 GHz AP when no 5 GHz AP exists', () {
      final summary = ScanSummary.fromRecords(<WifiScanRecord>[
        _makeRecord(bssid: '11:22:33:44:55:01', freqMhz: 2412, rssiDbm: -65),
        _makeRecord(bssid: '0c:8e:29:aa:bb:cc', freqMhz: 6155, rssiDbm: -52),
      ]);
      expect(summary.formatReadout(), '2 saved · 6 GHz 0C:8E:29 · -52 dBm');
    });
  });

  group('signalColor thresholds', () {
    test('maps exact RSSI boundaries to dark-theme semantic colors', () {
      expect(signalColor(-30), AppColors.accentEmerald);
      expect(signalColor(-60), AppColors.accentEmerald);
      expect(signalColor(-61), AppColors.textSecondary);
      expect(signalColor(-75), AppColors.textSecondary);
      expect(signalColor(-76), AppColors.accentAmber);
      expect(signalColor(-95), AppColors.accentAmber);
    });
  });
}
