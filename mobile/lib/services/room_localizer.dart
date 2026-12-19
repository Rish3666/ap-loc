import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../models/wifi_scan_record.dart';
import 'wifi_scanner_service.dart';

/// Minimal AP observation accepted by [RoomLocalizer].
class WifiApReading {
  const WifiApReading({
    required this.ssid,
    required this.bssid,
    required this.rssiDbm,
    this.freqMhz = 0,
  });

  factory WifiApReading.fromScannedAccessPoint(ScannedAccessPoint ap) =>
      WifiApReading(
        ssid: ap.ssid,
        bssid: ap.bssid,
        rssiDbm: ap.rssiDbm,
        freqMhz: ap.freqMhz,
      );

  factory WifiApReading.fromRecord(WifiScanRecord record) => WifiApReading(
    ssid: record.ssid,
    bssid: record.bssid,
    rssiDbm: record.rssiDbm,
    freqMhz: record.freqMhz,
  );

  final String ssid;
  final String bssid;
  final int rssiDbm;
  final int freqMhz;
}

/// Exported per-room median dBm centroid stored in `assets/room_model.json`.
class RoomCentroid {
  const RoomCentroid({
    required this.building,
    required this.floor,
    required this.room,
    required this.scanCount,
    required this.norm,
    required this.aps,
  });

  factory RoomCentroid.fromJson(Map<String, dynamic> json) {
    final rawAps = json['aps'] as Map<String, dynamic>? ?? const {};
    final parsedAps = <String, double>{};
    rawAps.forEach((key, value) {
      if (value is num) {
        parsedAps[key.toLowerCase()] = value.toDouble();
      }
    });

    return RoomCentroid(
      building: (json['building'] ?? '').toString(),
      floor: (json['floor'] ?? '').toString(),
      room: (json['room'] ?? '').toString(),
      scanCount: (json['scan_count'] as num?)?.toInt() ?? 0,
      norm: (json['norm'] as num?)?.toDouble() ?? 0.0,
      aps: Map<String, double>.unmodifiable(parsedAps),
    );
  }

  final String building;
  final String floor;
  final String room;
  final int scanCount;
  final double norm;
  final Map<String, double> aps;
}

/// Single ranked room prediction produced by [RoomLocalizer].
class RoomCandidate {
  const RoomCandidate({
    required this.building,
    required this.floor,
    required this.room,
    required this.score,
    required this.matchedApCount,
    required this.totalModelApCount,
  });

  final String building;
  final String floor;
  final String room;
  final double score;
  final int matchedApCount;
  final int totalModelApCount;
}

/// Full output of one offline room localization inference pass.
class LocalizationResult {
  const LocalizationResult({
    required this.topMatch,
    required this.top3,
    required this.margin,
    required this.campusApCount,
    required this.timestampMs,
  });

  static const LocalizationResult empty = LocalizationResult(
    topMatch: null,
    top3: <RoomCandidate>[],
    margin: 0.0,
    campusApCount: 0,
    timestampMs: 0,
  );

  final RoomCandidate? topMatch;
  final List<RoomCandidate> top3;

  /// Cosine score gap between rank #1 and rank #2 (0.0–1.0).
  final double margin;

  /// Count of unique grouped campus AP prefixes observed in the query scan.
  final int campusApCount;
  final int timestampMs;

  bool get hasMatch => topMatch != null && campusApCount > 0;
}

/// Pure-Dart offline Wi-Fi room localizer using `Centroid Median Cosine powed_e`.
///
/// Mirrors `scripts/export_model.py`:
/// - Filters readings to [campusSsids].
/// - Groups by lowercase `bssid.substring(0, 16)` using max RSSI per group.
/// - Transforms RSSI via `p(x) = ((x - missDbm) / (-missDbm))^powExp` (`0` if `x <= missDbm`).
/// - Ranks rooms by cosine similarity against sparse room median centroids.
class RoomLocalizer {
  RoomLocalizer({
    required this.modelVersion,
    required this.algorithm,
    required this.missDbm,
    required this.powExp,
    required Set<String> campusSsids,
    required List<RoomCentroid> rooms,
  }) : campusSsids = Set<String>.unmodifiable(campusSsids),
       rooms = List<RoomCentroid>.unmodifiable(rooms),
       _effectiveNorms = rooms
           .map(
             (rm) => rm.norm > 0.0
                 ? rm.norm
                 : _computeNorm(rm.aps.values, missDbm, powExp),
           )
           .toList(growable: false);

  factory RoomLocalizer.fromJsonString(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('room_model.json root must be an object.');
    }
    return RoomLocalizer.fromJson(decoded);
  }

  factory RoomLocalizer.fromJson(Map<String, dynamic> json) {
    final rawSsids = json['campus_ssids'] as List<dynamic>? ?? const [];
    final ssids = rawSsids.map((e) => e.toString()).toSet();
    final rawRooms = json['rooms'] as List<dynamic>? ?? const [];
    final rooms = rawRooms
        .map((e) => RoomCentroid.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);

    return RoomLocalizer(
      modelVersion: (json['model_version'] as num?)?.toInt() ?? 1,
      algorithm: (json['algorithm'] ?? 'centroid_median_cosine_powed_e')
          .toString(),
      missDbm: (json['miss_dbm'] as num?)?.toDouble() ?? -100.0,
      powExp: (json['pow_exp'] as num?)?.toDouble() ?? math.e,
      campusSsids: ssids,
      rooms: rooms,
    );
  }

  static const String defaultAssetPath = 'assets/room_model.json';

  static Future<RoomLocalizer> loadAsset([
    String path = defaultAssetPath,
  ]) async {
    final raw = await rootBundle.loadString(path);
    return RoomLocalizer.fromJsonString(raw);
  }

  final int modelVersion;
  final String algorithm;
  final double missDbm;
  final double powExp;
  final Set<String> campusSsids;
  final List<RoomCentroid> rooms;
  final List<double> _effectiveNorms;

  static double _powedWith(double rssiDbm, double missDbm, double powExp) {
    if (rssiDbm <= missDbm || missDbm >= 0.0) return 0.0;
    final x = (rssiDbm - missDbm) / (-missDbm);
    return math.pow(x, powExp).toDouble();
  }

  static double _computeNorm(
    Iterable<double> rssiValues,
    double missDbm,
    double powExp,
  ) {
    var sumSq = 0.0;
    for (final v in rssiValues) {
      final p = _powedWith(v, missDbm, powExp);
      sumSq += p * p;
    }
    return math.sqrt(sumSq);
  }

  /// Transforms RSSI in dBm to the non-linear `powed_e` feature space.
  double powed(double rssiDbm) => _powedWith(rssiDbm, missDbm, powExp);

  /// Normalizes a BSSID to the 16-character physical-radio prefix (`aa:bb:cc:dd:ee:f`).
  static String apKey(String bssid) {
    final clean = bssid.trim().toLowerCase();
    return clean.length >= 16 ? clean.substring(0, 16) : clean;
  }

  /// Runs offline localization from [ScannedAccessPoint] results.
  LocalizationResult predictScanned(
    List<ScannedAccessPoint> accessPoints, {
    int? timestampMs,
  }) {
    final readings = accessPoints
        .map(WifiApReading.fromScannedAccessPoint)
        .toList(growable: false);
    return predict(readings, timestampMs: timestampMs);
  }

  /// Runs offline localization over raw AP [readings].
  LocalizationResult predict(
    List<WifiApReading> readings, {
    int? timestampMs,
  }) {
    final resolvedTimestamp =
        timestampMs ?? DateTime.now().millisecondsSinceEpoch;
    if (readings.isEmpty || rooms.isEmpty) {
      return LocalizationResult(
        topMatch: null,
        top3: const <RoomCandidate>[],
        margin: 0.0,
        campusApCount: 0,
        timestampMs: resolvedTimestamp,
      );
    }

    // Filter to campus SSIDs and collapse virtual BSSIDs via max RSSI.
    final grouped = <String, double>{};
    for (final reading in readings) {
      if (campusSsids.isNotEmpty && !campusSsids.contains(reading.ssid)) {
        continue;
      }
      final key = apKey(reading.bssid);
      final rssi = reading.rssiDbm.toDouble();
      final prev = grouped[key];
      if (prev == null || rssi > prev) {
        grouped[key] = rssi;
      }
    }

    if (grouped.isEmpty) {
      return LocalizationResult(
        topMatch: null,
        top3: const <RoomCandidate>[],
        margin: 0.0,
        campusApCount: 0,
        timestampMs: resolvedTimestamp,
      );
    }

    final queryPow = <String, double>{};
    var qNormSq = 0.0;
    grouped.forEach((key, rssi) {
      final p = powed(rssi);
      if (p > 0.0) {
        queryPow[key] = p;
        qNormSq += p * p;
      }
    });
    final qNorm = math.sqrt(qNormSq);

    final candidates = <RoomCandidate>[];
    for (var i = 0; i < rooms.length; i++) {
      final room = rooms[i];
      final rNorm = _effectiveNorms[i];
      var dot = 0.0;
      var matched = 0;

      if (qNorm > 0.0 && rNorm > 0.0) {
        queryPow.forEach((key, qp) {
          final roomDbm = room.aps[key];
          if (roomDbm != null) {
            matched++;
            dot += qp * powed(roomDbm);
          }
        });
      }

      final rawScore = (qNorm > 0.0 && rNorm > 0.0) ? dot / (qNorm * rNorm) : 0.0;
      final score = rawScore.clamp(0.0, 1.0);
      candidates.add(
        RoomCandidate(
          building: room.building,
          floor: room.floor,
          room: room.room,
          score: score,
          matchedApCount: matched,
          totalModelApCount: room.aps.length,
        ),
      );
    }

    candidates.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      final byFloor = a.floor.compareTo(b.floor);
      if (byFloor != 0) return byFloor;
      return a.room.compareTo(b.room);
    });

    final topMatch = candidates.first;
    final top3 = List<RoomCandidate>.unmodifiable(candidates.take(3));
    final margin = candidates.length >= 2
        ? (candidates[0].score - candidates[1].score).clamp(0.0, 1.0)
        : topMatch.score;

    return LocalizationResult(
      topMatch: topMatch,
      top3: top3,
      margin: margin,
      campusApCount: grouped.length,
      timestampMs: resolvedTimestamp,
    );
  }
}
