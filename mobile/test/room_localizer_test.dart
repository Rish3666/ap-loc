import 'dart:convert';
import 'dart:math' as math;

import 'package:campus_mapper/services/room_localizer.dart';
import 'package:flutter_test/flutter_test.dart';

String _sampleModelJson() {
  return jsonEncode(<String, Object?>{
    'model_version': 1,
    'algorithm': 'centroid_median_cosine_powed_e',
    'miss_dbm': -100,
    'pow_exp': math.e,
    'campus_ssids': <String>[
      'WoUniversity Mgmt',
      'WoUniversity Students',
      'WOU_SMgmt',
      'WoU_Students',
    ],
    'rooms': <Map<String, Object?>>[
      <String, Object?>{
        'building': 'Law-block',
        'floor': '2',
        'room': 'Classroom 204',
        'scan_count': 3,
        'norm': 0.0, // force RoomLocalizer to compute norm consistently
        'aps': <String, double>{
          'aa:bb:cc:dd:ee:1': -52.0,
          'aa:bb:cc:dd:ee:2': -65.0,
          '11:22:33:44:55:1': -82.0,
        },
      },
      <String, Object?>{
        'building': 'Law-block',
        'floor': '1',
        'room': 'Classroom 101',
        'scan_count': 4,
        'norm': 0.0,
        'aps': <String, double>{
          'aa:bb:cc:dd:ee:1': -80.0,
          '11:22:33:44:55:1': -50.0,
          '22:33:44:55:66:1': -62.0,
        },
      },
      <String, Object?>{
        'building': 'Law-block',
        'floor': '4',
        'room': 'Seminar Hall',
        'scan_count': 2,
        'norm': 0.0,
        'aps': <String, double>{
          '33:44:55:66:77:1': -48.0,
          '44:55:66:77:88:1': -64.0,
        },
      },
      <String, Object?>{
        'building': 'Law-block',
        'floor': '0',
        'room': 'Moot Court (E-008)',
        'scan_count': 3,
        'norm': 0.0,
        'aps': <String, double>{
          '55:66:77:88:99:1': -55.0,
          '66:77:88:99:aa:1': -70.0,
        },
      },
    ],
  });
}

void main() {
  late RoomLocalizer localizer;

  setUp(() {
    localizer = RoomLocalizer.fromJsonString(_sampleModelJson());
  });

  group('RoomLocalizer math and parsing', () {
    test('loads JSON metadata and computes powed_e monotonically', () {
      expect(localizer.modelVersion, 1);
      expect(localizer.missDbm, -100.0);
      expect(localizer.powExp, closeTo(math.e, 1e-12));
      expect(localizer.rooms.length, 4);

      expect(localizer.powed(-120), 0.0);
      expect(localizer.powed(-100), 0.0);
      expect(localizer.powed(0), closeTo(1.0, 1e-12));

      final p90 = localizer.powed(-90);
      final p70 = localizer.powed(-70);
      final p50 = localizer.powed(-50);
      final p30 = localizer.powed(-30);
      expect(p90, greaterThan(0.0));
      expect(p70, greaterThan(p90));
      expect(p50, greaterThan(p70));
      expect(p30, greaterThan(p50));
      expect(p50, closeTo(math.pow(0.5, math.e).toDouble(), 1e-12));
    });

    test('apKey normalizes case, whitespace, and truncates to 16 chars', () {
      expect(RoomLocalizer.apKey('  AA:BB:CC:DD:EE:1F  '), 'aa:bb:cc:dd:ee:1');
      expect(RoomLocalizer.apKey('aa:bb:cc'), 'aa:bb:cc');
    });
  });

  group('RoomLocalizer filtering, grouping, and prediction', () {
    test('filters out non-campus SSIDs and handles empty scans safely', () {
      final emptyResult = localizer.predict(const <WifiApReading>[]);
      expect(emptyResult.hasMatch, isFalse);
      expect(emptyResult.topMatch, isNull);
      expect(emptyResult.top3, isEmpty);
      expect(emptyResult.campusApCount, 0);

      final hotspotOnly = localizer.predict(const <WifiApReading>[
        WifiApReading(
          ssid: 'iPhone Hotspot',
          bssid: 'aa:bb:cc:dd:ee:10',
          rssiDbm: -35,
        ),
        WifiApReading(
          ssid: 'UnknownWiFi',
          bssid: '11:22:33:44:55:10',
          rssiDbm: -40,
        ),
      ]);
      expect(hotspotOnly.hasMatch, isFalse);
      expect(hotspotOnly.topMatch, isNull);
      expect(hotspotOnly.campusApCount, 0);
    });

    test('groups bssid[:16] using max RSSI across virtual SSIDs', () {
      final result = localizer.predict(const <WifiApReading>[
        // Same physical radio prefix aa:bb:cc:dd:ee:1 with two SSIDs
        WifiApReading(
          ssid: 'WoUniversity Mgmt',
          bssid: 'AA:BB:CC:DD:EE:18',
          rssiDbm: -88,
        ),
        WifiApReading(
          ssid: 'WoUniversity Students',
          bssid: 'aa:bb:cc:dd:ee:1c',
          rssiDbm: -51,
        ),
        // Second radio for Classroom 204
        WifiApReading(
          ssid: 'WoU_Students',
          bssid: 'AA:BB:CC:DD:EE:28',
          rssiDbm: -64,
        ),
        // Strong unrelated hotspot must be ignored
        WifiApReading(
          ssid: 'RandomHotspot',
          bssid: '33:44:55:66:77:10',
          rssiDbm: -20,
        ),
      ], timestampMs: 123456);

      expect(result.hasMatch, isTrue);
      expect(result.campusApCount, 2);
      expect(result.timestampMs, 123456);
      expect(result.topMatch!.room, 'Classroom 204');
      expect(result.topMatch!.floor, '2');
      expect(result.topMatch!.building, 'Law-block');
      expect(result.topMatch!.matchedApCount, 2);
      expect(result.top3.length, 3);
      expect(result.top3[0].score, inInclusiveRange(0.0, 1.0));
      expect(result.top3[0].score, greaterThan(result.top3[1].score));
      expect(result.top3[1].score, greaterThanOrEqualTo(result.top3[2].score));
      expect(
        result.margin,
        closeTo(result.top3[0].score - result.top3[1].score, 1e-12),
      );
    });

    test('preserves predicted room under +6 dB cross-phone offset', () {
      const baseReadings = <WifiApReading>[
        WifiApReading(
          ssid: 'WoUniversity Mgmt',
          bssid: '11:22:33:44:55:18',
          rssiDbm: -54,
        ),
        WifiApReading(
          ssid: 'WoUniversity Students',
          bssid: '22:33:44:55:66:18',
          rssiDbm: -66,
        ),
        WifiApReading(
          ssid: 'WOU_SMgmt',
          bssid: 'aa:bb:cc:dd:ee:18',
          rssiDbm: -84,
        ),
      ];
      final shiftedReadings = baseReadings
          .map(
            (r) => WifiApReading(
              ssid: r.ssid,
              bssid: r.bssid,
              rssiDbm: r.rssiDbm + 6,
            ),
          )
          .toList(growable: false);

      final basePred = localizer.predict(baseReadings);
      final shiftedPred = localizer.predict(shiftedReadings);

      expect(basePred.topMatch!.room, 'Classroom 101');
      expect(shiftedPred.topMatch!.room, 'Classroom 101');
      expect(shiftedPred.topMatch!.floor, '1');
      expect(shiftedPred.topMatch!.score, greaterThan(0.95));
    });
  });
}
