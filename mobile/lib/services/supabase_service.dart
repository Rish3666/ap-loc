import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/wifi_scan_record.dart';
import 'supabase_config.dart';

/// HTTP response snapshot returned by [SupabaseTransport].
class SupabaseHttpResponse {
  const SupabaseHttpResponse({
    required this.statusCode,
    required this.body,
  });

  final int statusCode;
  final String body;
}

/// Minimal HTTP transport abstraction so [SupabaseService] stays pure Dart
/// with zero extra pub dependencies and deterministic unit tests.
abstract class SupabaseTransport {
  Future<SupabaseHttpResponse> send({
    required String method,
    required Uri uri,
    required Map<String, String> headers,
    String? body,
    required Duration timeout,
  });

  void close();
}

/// Production [SupabaseTransport] backed by `dart:io`'s [HttpClient].
class IoSupabaseTransport implements SupabaseTransport {
  IoSupabaseTransport({HttpClient? client})
    : _client = client ?? HttpClient(),
      _ownsClient = client == null;

  final HttpClient _client;
  final bool _ownsClient;

  @override
  Future<SupabaseHttpResponse> send({
    required String method,
    required Uri uri,
    required Map<String, String> headers,
    String? body,
    required Duration timeout,
  }) async {
    final request = await _client.openUrl(method, uri).timeout(timeout);
    headers.forEach(request.headers.set);
    if (body != null) {
      final bytes = utf8.encode(body);
      request.contentLength = bytes.length;
      request.add(bytes);
    }
    final response = await request.close().timeout(timeout);
    final responseBody = await utf8.decoder.bind(response).join().timeout(timeout);
    return SupabaseHttpResponse(
      statusCode: response.statusCode,
      body: responseBody,
    );
  }

  @override
  void close() {
    if (_ownsClient) {
      _client.close(force: true);
    }
  }
}

/// Error raised when a Supabase REST request fails or returns non-2xx.
class SupabaseException implements Exception {
  const SupabaseException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => statusCode == null
      ? 'SupabaseException: $message'
      : 'SupabaseException($statusCode): $message';
}

/// Aggregated AP lookup row from the `public.access_points` view over
/// `public.survey_scans`.
class AccessPointEntry {
  const AccessPointEntry({
    required this.bssid,
    this.ssid,
    required this.building,
    required this.floor,
    required this.room,
    required this.bandGhz,
    required this.medianRssi,
    required this.sampleCount,
    required this.isSharedZone,
  });

  factory AccessPointEntry.fromJson(Map<String, dynamic> json) {
    return AccessPointEntry(
      bssid: (json['bssid'] as String).trim().toLowerCase(),
      ssid: json['ssid'] as String?,
      building: json['building'] as String,
      floor: json['floor'] as String,
      room: json['room'] as String,
      bandGhz: (json['band_ghz'] as num).toDouble(),
      medianRssi: (json['median_rssi'] as num).toInt(),
      sampleCount: (json['sample_count'] as num).toInt(),
      isSharedZone: (json['is_shared_zone'] as bool?) ?? false,
    );
  }

  final String bssid;
  final String? ssid;
  final String building;
  final String floor;
  final String room;
  final double bandGhz;
  final int medianRssi;
  final int sampleCount;
  final bool isSharedZone;
}

/// Localization estimate returned by [SupabaseService.locateScan].
class LocateMatch {
  const LocateMatch({
    required this.building,
    required this.floor,
    required this.room,
    required this.confidence,
    required this.matchedBssid,
    required this.marginDbm,
    required this.isSharedZone,
  });

  final String building;
  final String floor;
  final String room;

  /// `'high'`, `'medium'`, or `'low'`.
  final String confidence;
  final String matchedBssid;
  final int? marginDbm;
  final bool isSharedZone;
}

/// Direct PostgREST client for `pro loc tra` using only `sb_publishable_...`.
///
/// - Writes survey scans to the single table `public.survey_scans` (`Prefer: return=minimal`).
/// - Reads live aggregated AP rows (including `ssid`) from the `public.access_points` view.
class SupabaseService {
  SupabaseService({
    SupabaseConfig? config,
    SupabaseTransport? transport,
    this.timeout = const Duration(seconds: 10),
  }) : config = config ?? SupabaseConfig.fromEnvironment,
       _transport = transport ?? IoSupabaseTransport(),
       _ownsTransport = transport == null;

  static const int _queryChunkSize = 60;
  static const String _apSelectColumns =
      'bssid,ssid,building,floor,room,band_ghz,median_rssi,sample_count,is_shared_zone';

  final SupabaseConfig config;
  final SupabaseTransport _transport;
  final bool _ownsTransport;
  final Duration timeout;

  /// Uploads one scan batch to `public.survey_scans`.
  ///
  /// Uses `Prefer: return=minimal` for lightweight batch inserts.
  Future<int> uploadScanRecords(List<WifiScanRecord> records) async {
    if (records.isEmpty) return 0;
    if (!config.isConfigured) {
      throw const SupabaseException('Supabase is not configured.');
    }

    final payload = records.map(recordToSurveyRow).toList(growable: false);
    final uri = Uri.parse('${config.normalizedBaseUrl}/rest/v1/survey_scans');

    try {
      final response = await _transport.send(
        method: 'POST',
        uri: uri,
        headers: <String, String>{
          'apikey': config.publishableKey,
          'Content-Type': 'application/json; charset=utf-8',
          'Prefer': 'return=minimal',
        },
        body: jsonEncode(payload),
        timeout: timeout,
      );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw SupabaseException(
          'Upload failed',
          statusCode: response.statusCode,
        );
      }
      return payload.length;
    } on SupabaseException {
      rethrow;
    } on TimeoutException {
      throw const SupabaseException('Sync timed out.');
    } catch (_) {
      throw const SupabaseException('Could not reach server.');
    }
  }

  /// Queries real rows from `public.access_points` matching [bssids].
  Future<List<AccessPointEntry>> fetchAccessPointsByBssids(
    List<String> bssids,
  ) async {
    if (!config.isConfigured) {
      throw const SupabaseException('Supabase is not configured.');
    }

    final normalized = bssids
        .map((b) => b.trim().toLowerCase())
        .where((b) => b.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    if (normalized.isEmpty) return const <AccessPointEntry>[];

    final results = <AccessPointEntry>[];
    for (var start = 0; start < normalized.length; start += _queryChunkSize) {
      final end = (start + _queryChunkSize < normalized.length)
          ? start + _queryChunkSize
          : normalized.length;
      final chunk = normalized.sublist(start, end);
      final inList = chunk.map((b) => '"$b"').join(',');
      final uri = Uri.parse('${config.normalizedBaseUrl}/rest/v1/access_points')
          .replace(
            queryParameters: <String, String>{
              'select': _apSelectColumns,
              'bssid': 'in.($inList)',
            },
          );

      try {
        final response = await _transport.send(
          method: 'GET',
          uri: uri,
          headers: <String, String>{
            'apikey': config.publishableKey,
          },
          timeout: timeout,
        );

        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw SupabaseException(
            'Lookup failed',
            statusCode: response.statusCode,
          );
        }

        final decoded = jsonDecode(response.body);
        if (decoded is! List<dynamic>) {
          throw const SupabaseException('Unexpected lookup response.');
        }

        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            results.add(AccessPointEntry.fromJson(item));
          }
        }
      } on SupabaseException {
        rethrow;
      } on TimeoutException {
        throw const SupabaseException('Lookup timed out.');
      } catch (_) {
        throw const SupabaseException('Could not reach server.');
      }
    }

    return results;
  }

  /// Queries `public.access_points` for [observations] and predicts location.
  Future<LocateMatch?> locateScan(List<WifiScanRecord> observations) async {
    if (observations.isEmpty) return null;
    final bssids = observations.map((r) => r.bssid).toList(growable: false);
    final knownAps = await fetchAccessPointsByBssids(bssids);
    return matchAccessPoints(observations, knownAps);
  }

  /// Converts a [WifiScanRecord] to a `public.survey_scans` JSON row.
  ///
  /// Lowercases `bssid` and encodes blank `device_model`, `spot`, and `ssid`
  /// as SQL `NULL`.
  static Map<String, Object?> recordToSurveyRow(WifiScanRecord record) {
    final cleanDevice = record.deviceModel.trim();
    final cleanSpot = record.spot.trim();
    final cleanSsid = record.ssid.trim();
    return <String, Object?>{
      'scan_id': record.scanId.trim(),
      'timestamp_ms': record.timestampMs,
      'device_model': cleanDevice.isEmpty ? null : cleanDevice,
      'building': record.building.trim(),
      'floor': record.floor.trim(),
      'room': record.room.trim(),
      'spot': cleanSpot.isEmpty ? null : cleanSpot,
      'ssid': cleanSsid.isEmpty ? null : cleanSsid,
      'bssid': record.bssid.trim().toLowerCase(),
      'rssi_dbm': record.rssiDbm,
      'freq_mhz': record.freqMhz,
    };
  }

  /// Pure localization matcher prioritizing 5 GHz APs over 2.4 GHz and
  /// scoring confidence by top-1 vs top-2 RSSI margin (`>= 10 dBm` = `high`).
  static LocateMatch? matchAccessPoints(
    List<WifiScanRecord> observations,
    List<AccessPointEntry> knownAps,
  ) {
    if (observations.isEmpty || knownAps.isEmpty) return null;

    // Deduplicate live scan per lowercase BSSID keeping strongest RSSI.
    final liveByBssid = <String, ({int rssiDbm, int freqMhz})>{};
    for (final obs in observations) {
      final bssid = obs.bssid.trim().toLowerCase();
      if (bssid.isEmpty) continue;
      final existing = liveByBssid[bssid];
      if (existing == null || obs.rssiDbm > existing.rssiDbm) {
        liveByBssid[bssid] = (rssiDbm: obs.rssiDbm, freqMhz: obs.freqMhz);
      }
    }

    final matched5Ghz = <({int rssiDbm, AccessPointEntry ap})>[];
    final matchedOther = <({int rssiDbm, AccessPointEntry ap})>[];

    for (final ap in knownAps) {
      final bssid = ap.bssid.trim().toLowerCase();
      final live = liveByBssid[bssid];
      if (live == null) continue;
      final is5Ghz = live.freqMhz >= 5000 || ap.bandGhz >= 5.0;
      if (is5Ghz) {
        matched5Ghz.add((rssiDbm: live.rssiDbm, ap: ap));
      } else {
        matchedOther.add((rssiDbm: live.rssiDbm, ap: ap));
      }
    }

    final candidates = matched5Ghz.isNotEmpty ? matched5Ghz : matchedOther;
    if (candidates.isEmpty) return null;

    candidates.sort((a, b) {
      final byRssi = b.rssiDbm.compareTo(a.rssiDbm);
      if (byRssi != 0) return byRssi;
      return a.ap.bssid.compareTo(b.ap.bssid);
    });

    final top = candidates.first;
    final int? marginDbm =
        candidates.length >= 2 ? top.rssiDbm - candidates[1].rssiDbm : null;

    final String confidence;
    if (top.ap.isSharedZone) {
      confidence = 'low';
    } else if (marginDbm == null) {
      confidence = 'medium';
    } else if (marginDbm >= 10) {
      confidence = 'high';
    } else if (marginDbm >= 5) {
      confidence = 'medium';
    } else {
      confidence = 'low';
    }

    return LocateMatch(
      building: top.ap.building,
      floor: top.ap.floor,
      room: top.ap.room,
      confidence: confidence,
      matchedBssid: top.ap.bssid,
      marginDbm: marginDbm,
      isSharedZone: top.ap.isSharedZone,
    );
  }

  void dispose() {
    if (_ownsTransport) {
      _transport.close();
    }
  }
}
