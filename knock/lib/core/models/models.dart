import 'package:flutter/foundation.dart';

/// Granularity / confidence of a campus location estimate.
enum LocationConfidence {
  room,
  floor,
  block,
  unknown;

  String get label => switch (this) {
    LocationConfidence.room => 'Room match',
    LocationConfidence.floor => 'Floor only',
    LocationConfidence.block => 'Block only',
    LocationConfidence.unknown => 'Uncertain',
  };
}

/// Professor availability status shown to students.
enum Availability {
  free,
  busy,
  inClass,
  offDuty;

  String get label => switch (this) {
    Availability.free => 'Free',
    Availability.busy => 'Busy',
    Availability.inClass => 'In class',
    Availability.offDuty => 'Off duty',
  };
}

/// Shape-coded status indicators (never communicated by color alone).
enum StatusKind {
  /// Filled dot — fresh live reading (`<= 15 min`).
  live,

  /// Hollow dot — stale reading (`> 15 min`).
  stale,

  /// Dashed outline — unavailable, paused, off duty, or unknown.
  unavailable,
}

/// Runtime permission state exposed by `PermissionService`.
enum PermissionState {
  unknown,
  granted,
  denied,
  permanentlyDenied,
}

/// Scenarios available for deterministic mock UI preview and tests.
enum MockScenario {
  liveRoom,
  floorOnly,
  blockOnly,
  uncertain,
  stale,
  paused,
  offDuty,
  longLabels,
  offline,
  error,
  loading,
}

/// Authenticated professor profile and live sharing state.
@immutable
class Professor {
  const Professor({
    required this.id,
    required this.name,
    required this.department,
    required this.email,
    required this.isSharing,
    required this.availability,
    required this.note,
    this.pausedUntil,
  });

  final String id;
  final String name;
  final String department;
  final String email;
  final bool isSharing;
  final Availability availability;
  final String note;
  final DateTime? pausedUntil;

  bool get isPaused => pausedUntil != null;

  Professor copyWith({
    String? id,
    String? name,
    String? department,
    String? email,
    bool? isSharing,
    Availability? availability,
    String? note,
    DateTime? pausedUntil,
    bool clearPausedUntil = false,
  }) {
    return Professor(
      id: id ?? this.id,
      name: name ?? this.name,
      department: department ?? this.department,
      email: email ?? this.email,
      isSharing: isSharing ?? this.isSharing,
      availability: availability ?? this.availability,
      note: note ?? this.note,
      pausedUntil: clearPausedUntil ? null : (pausedUntil ?? this.pausedUntil),
    );
  }
}

/// Estimated indoor campus location.
@immutable
class LocationEstimate {
  const LocationEstimate({
    required this.block,
    required this.floor,
    this.room,
    required this.confidence,
    required this.updatedAt,
  });

  final String block;
  final String floor;
  final String? room;
  final LocationConfidence confidence;
  final DateTime updatedAt;
}

/// Single AP entry inside a [ScanResult].
@immutable
class ScannedAp {
  const ScannedAp({
    required this.bssid,
    required this.ssid,
    required this.rssi,
    required this.frequency,
  });

  final String bssid;
  final String ssid;
  final int rssi;
  final int frequency;

  String get bandLabel {
    if (frequency >= 5925) return '6 GHz';
    if (frequency >= 5000) return '5 GHz';
    if (frequency >= 2400) return '2.4 GHz';
    return 'Unknown';
  }
}

/// One Wi-Fi scan snapshot containing all detected APs.
@immutable
class ScanResult {
  const ScanResult({
    required this.timestamp,
    required this.aps,
  });

  final DateTime timestamp;
  final List<ScannedAp> aps;

  ScannedAp? get topAp {
    if (aps.isEmpty) return null;
    var best = aps.first;
    for (var i = 1; i < aps.length; i++) {
      if (aps[i].rssi > best.rssi) best = aps[i];
    }
    return best;
  }
}

/// Backend/local runtime configuration parameters.
@immutable
class AppConfig {
  const AppConfig({
    this.scanIntervalMinutes = 3,
    this.marginDb = 10,
    this.debounceCount = 2,
  });

  final int scanIntervalMinutes;
  final int marginDb;
  final int debounceCount;
}
