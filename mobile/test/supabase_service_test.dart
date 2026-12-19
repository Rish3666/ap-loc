import 'dart:convert';

import 'package:campus_mapper/models/wifi_scan_record.dart';
import 'package:campus_mapper/services/supabase_config.dart';
import 'package:campus_mapper/services/supabase_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _RecordingTransport implements SupabaseTransport {
  _RecordingTransport(this._handler);

  final SupabaseHttpResponse Function(
    String method,
    Uri uri,
    Map<String, String> headers,
    String? body,
  ) _handler;

  final List<({String method, Uri uri, Map<String, String> headers, String? body})>
      requests = [];
  bool closed = false;

  @override
  Future<SupabaseHttpResponse> send({
    required String method,
    required Uri uri,
    required Map<String, String> headers,
    String? body,
    required Duration timeout,
  }) async {
    requests.add((method: method, uri: uri, headers: headers, body: body));
    return _handler(method, uri, headers, body);
  }

  @override
  void close() {
    closed = true;
  }
}

WifiScanRecord _scan({
  required String bssid,
  required int rssiDbm,
  int freqMhz = 5180,
  String spot = '',
  String ssid = 'CampusWiFi',
  String deviceModel = 'Pixel 8',
}) {
  return WifiScanRecord(
    scanId: 'scan_1',
    timestampMs: 1734567890000,
    deviceModel: deviceModel,
    building: 'ENG',
    floor: '2',
    room: '204',
    spot: spot,
    ssid: ssid,
    bssid: bssid,
    rssiDbm: rssiDbm,
    freqMhz: freqMhz,
  );
}

void main() {
  const config = SupabaseConfig(
    url: 'https://example.supabase.co/',
    publishableKey: 'sb_publishable_test_key',
  );

  group('SupabaseService.uploadScanRecords', () {
    test('posts lowercase bssid, NULL blanks, and Prefer: return=minimal', () async {
      final transport = _RecordingTransport(
        (_, _, _, _) => const SupabaseHttpResponse(statusCode: 201, body: ''),
      );
      final service = SupabaseService(config: config, transport: transport);

      final count = await service.uploadScanRecords(<WifiScanRecord>[
        _scan(
          bssid: 'A4:2B:8C:11:22:33',
          rssiDbm: -54,
          spot: '',
          ssid: '  ',
          deviceModel: '',
        ),
      ]);

      expect(count, 1);
      expect(transport.requests.length, 1);
      final req = transport.requests.single;
      expect(req.method, 'POST');
      expect(req.uri.toString(), 'https://example.supabase.co/rest/v1/survey_scans');
      expect(req.headers['apikey'], 'sb_publishable_test_key');
      expect(req.headers['Prefer'], 'return=minimal');

      final body = jsonDecode(req.body!) as List<dynamic>;
      final row = body.single as Map<String, dynamic>;
      expect(row['bssid'], 'a4:2b:8c:11:22:33');
      expect(row['spot'], isNull);
      expect(row['ssid'], isNull);
      expect(row['device_model'], isNull);
      expect(row['rssi_dbm'], -54);
      expect(row['freq_mhz'], 5180);
    });

    test('throws SupabaseException on non-2xx upload response', () async {
      final transport = _RecordingTransport(
        (_, _, _, _) => const SupabaseHttpResponse(statusCode: 403, body: 'denied'),
      );
      final service = SupabaseService(config: config, transport: transport);

      await expectLater(
        service.uploadScanRecords(<WifiScanRecord>[
          _scan(bssid: 'a4:2b:8c:11:22:33', rssiDbm: -60),
        ]),
        throwsA(isA<SupabaseException>()),
      );
    });
  });

  group('SupabaseService.locateScan', () {
    test('queries access_points and prioritizes 5 GHz over stronger 2.4 GHz', () async {
      final transport = _RecordingTransport(
        (method, uri, headers, _) {
          expect(method, 'GET');
          expect(uri.path, '/rest/v1/access_points');
          expect(headers['apikey'], 'sb_publishable_test_key');
          return SupabaseHttpResponse(
            statusCode: 200,
            body: jsonEncode(<Map<String, Object?>>[
              <String, Object?>{
                'bssid': '02:00:00:00:00:01',
                'ssid': 'CampusWiFi',
                'building': 'ENG',
                'floor': '2',
                'room': '204',
                'band_ghz': 5.0,
                'median_rssi': -58,
                'sample_count': 4,
                'is_shared_zone': false,
              },
              <String, Object?>{
                'bssid': '02:00:00:00:00:02',
                'ssid': 'CampusWiFi',
                'building': 'ENG',
                'floor': '2',
                'room': '205',
                'band_ghz': 5.0,
                'median_rssi': -72,
                'sample_count': 3,
                'is_shared_zone': false,
              },
              <String, Object?>{
                'bssid': '02:00:00:00:00:03',
                'ssid': 'CampusWiFi',
                'building': 'ENG',
                'floor': '1',
                'room': '101',
                'band_ghz': 2.4,
                'median_rssi': -48,
                'sample_count': 6,
                'is_shared_zone': false,
              },
            ]),
          );
        },
      );
      final service = SupabaseService(config: config, transport: transport);

      final match = await service.locateScan(<WifiScanRecord>[
        _scan(bssid: '02:00:00:00:00:01', rssiDbm: -55, freqMhz: 5180),
        _scan(bssid: '02:00:00:00:00:02', rssiDbm: -68, freqMhz: 5200),
        _scan(bssid: '02:00:00:00:00:03', rssiDbm: -45, freqMhz: 2437),
      ]);

      expect(match, isNotNull);
      expect(match!.building, 'ENG');
      expect(match.floor, '2');
      expect(match.room, '204');
      expect(match.matchedBssid, '02:00:00:00:00:01');
      expect(match.marginDbm, 13);
      expect(match.confidence, 'high');
    });
  });

  group('SupabaseService.matchAccessPoints', () {
    test('returns medium confidence for single AP or 5-9 dB margin', () {
      const ap1 = AccessPointEntry(
        bssid: 'aa:bb:cc:00:00:01',
        building: 'ENG',
        floor: '3',
        room: '301',
        bandGhz: 5.0,
        medianRssi: -60,
        sampleCount: 3,
        isSharedZone: false,
      );
      const ap2 = AccessPointEntry(
        bssid: 'aa:bb:cc:00:00:02',
        building: 'ENG',
        floor: '3',
        room: '302',
        bandGhz: 5.0,
        medianRssi: -66,
        sampleCount: 3,
        isSharedZone: false,
      );

      final single = SupabaseService.matchAccessPoints(
        <WifiScanRecord>[_scan(bssid: 'AA:BB:CC:00:00:01', rssiDbm: -58)],
        <AccessPointEntry>[ap1],
      );
      expect(single!.confidence, 'medium');
      expect(single.marginDbm, isNull);

      final mid = SupabaseService.matchAccessPoints(
        <WifiScanRecord>[
          _scan(bssid: 'aa:bb:cc:00:00:01', rssiDbm: -58),
          _scan(bssid: 'aa:bb:cc:00:00:02', rssiDbm: -64),
        ],
        <AccessPointEntry>[ap1, ap2],
      );
      expect(mid!.confidence, 'medium');
      expect(mid.marginDbm, 6);
    });

    test('returns low confidence for shared zone or <5 dB margin', () {
      const shared = AccessPointEntry(
        bssid: 'aa:bb:cc:00:00:01',
        building: 'ENG',
        floor: '3',
        room: '301',
        bandGhz: 5.0,
        medianRssi: -60,
        sampleCount: 5,
        isSharedZone: true,
      );
      final match = SupabaseService.matchAccessPoints(
        <WifiScanRecord>[_scan(bssid: 'aa:bb:cc:00:00:01', rssiDbm: -55)],
        <AccessPointEntry>[shared],
      );
      expect(match!.confidence, 'low');
      expect(match.isSharedZone, isTrue);
    });

    test('returns null when no observed BSSID is known', () {
      final match = SupabaseService.matchAccessPoints(
        <WifiScanRecord>[_scan(bssid: 'de:ad:be:ef:00:01', rssiDbm: -55)],
        const <AccessPointEntry>[
          AccessPointEntry(
            bssid: 'aa:bb:cc:00:00:01',
            building: 'ENG',
            floor: '3',
            room: '301',
            bandGhz: 5.0,
            medianRssi: -60,
            sampleCount: 3,
            isSharedZone: false,
          ),
        ],
      );
      expect(match, isNull);
    });
  });
}
