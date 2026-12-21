import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wifi_scan/wifi_scan.dart';

import '../models/models.dart';
import 'room_localizer.dart';
import 'services.dart';
import 'supabase_config.dart';

@immutable
class LocatedRoom {
  const LocatedRoom({
    required this.building,
    required this.floor,
    required this.room,
    required this.confidence,
  });

  final String building;
  final String floor;
  final String room;
  final double confidence;

  bool matchesRoom(LocatedRoom other) =>
      building == other.building && floor == other.floor && room == other.room;
}

/// Pure 2-consecutive-scan debouncer with a 5-minute heartbeat window.
class LocationDebouncer {
  LocationDebouncer({
    this.heartbeatInterval = const Duration(minutes: 5),
  });

  final Duration heartbeatInterval;

  LocatedRoom? _pending;
  LocatedRoom? _confirmed;
  DateTime? _lastSentAt;

  LocatedRoom? get confirmed => _confirmed;

  void reset() {
    _pending = null;
    _confirmed = null;
    _lastSentAt = null;
  }

  /// Feeds a new prediction from `locate_room`.
  /// Returns a [LocatedRoom] only when an upsert should be sent to Supabase
  /// (2 consecutive matching rooms AND either room changed or 5 min elapsed).
  LocatedRoom? ingest(LocatedRoom next, DateTime now) {
    final prevPending = _pending;
    _pending = next;

    // Require 2 consecutive matching predictions.
    if (prevPending == null || !prevPending.matchesRoom(next)) {
      return null;
    }

    final prevConfirmed = _confirmed;
    final lastSent = _lastSentAt;
    final roomChanged = prevConfirmed == null || !prevConfirmed.matchesRoom(next);
    final heartbeatDue =
        lastSent == null || now.difference(lastSent) >= heartbeatInterval;

    if (roomChanged || heartbeatDue) {
      _confirmed = next;
      _lastSentAt = now;
      return next;
    }
    return null;
  }
}

/// Manages the Android foreground service notification while Sharing is ON.
class KnockForegroundService {
  static bool _initialized = false;

  static void init() {
    if (_initialized) return;
    _initialized = true;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'knock_sharing_channel',
        channelName: 'PinHere Location Sharing',
        channelDescription: 'Keeps PinHere active while location sharing is on.',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(5000),
        autoRunOnBoot: false,
        allowWakeLock: true,
      ),
    );
  }

  static Future<void> start({String? roomText}) async {
    if (!Platform.isAndroid) return;
    init();
    final running = await FlutterForegroundTask.isRunningService;
    final text = roomText != null && roomText.isNotEmpty
        ? 'Sharing live · $roomText'
        : 'Sharing your campus location';
    if (running) {
      await FlutterForegroundTask.updateService(
        notificationTitle: 'PinHere',
        notificationText: text,
      );
      return;
    }
    await FlutterForegroundTask.startService(
      serviceId: 4001,
      notificationTitle: 'PinHere',
      notificationText: text,
    );
  }

  static Future<void> stop() async {
    if (!Platform.isAndroid) return;
    try {
      final running = await FlutterForegroundTask.isRunningService;
      if (running) {
        await FlutterForegroundTask.stopService();
      }
    } catch (_) {}
  }
}

/// Real Supabase-backed [ProfessorRepository] with live `faculty_locations`
/// upserts, `locate_room` RPC calls, 2-scan debounce, and foreground service.
class SupabaseProfessorRepository implements ProfessorRepository {
  SupabaseProfessorRepository({
    required this._client,
    required this._store,
    DateTime Function()? clock,
    this._localizer,
  }) : _clock = clock ?? DateTime.now;

  final SupabaseClient _client;
  final PreferencesStore _store;
  final DateTime Function() _clock;
  final LocationDebouncer _debouncer = LocationDebouncer();

  RoomLocalizer? _localizer;
  bool _localizerLoadAttempted = false;
  Timer? _scanTimer;
  Timer? _availabilitySyncTimer;
  bool _scanning = false;
  LocatedRoom? _lastLocated;
  String? _lastScanFingerprint;
  DateTime? _lastUpsertAt;
  final List<ScanResult> _recentScans = <ScanResult>[];

  String? get _uid {
    final authUid = _client.auth.currentUser?.id;
    if (authUid != null) return authUid;
    // Demo sign-in has no Supabase session. Use a local id so locating still
    // runs; database writes fail silently under RLS.
    return _store.demoSignedIn ? 'demo-professor' : null;
  }

  List<ScanResult> get recentScans => List<ScanResult>.unmodifiable(_recentScans);

  Future<Professor> _currentAsync() async {
    final now = _clock();
    final storedPause = _store.pausedUntil;
    DateTime? activePause = storedPause;
    var sharing = _store.sharingEnabled;

    if (storedPause != null && !storedPause.isAfter(now)) {
      await _store.setPausedUntil(null);
      activePause = null;
      if (!sharing) {
        await _store.setSharingEnabled(true);
        sharing = true;
      }
    }

    final user = _client.auth.currentUser;
    final email = _store.profileEmail.isNotEmpty
        ? _store.profileEmail
        : (user?.email ?? '');
    final name = formatProfessorDisplayName(
      _store.profileTitle,
      _store.profileName,
    );

    return Professor(
      id: user?.id ?? 'local',
      name: name,
      department: _store.profileDepartment,
      email: email,
      isSharing: sharing,
      availability: _store.availability,
      note: _store.note,
      pausedUntil: activePause,
    );
  }

  Future<void> _upsertRow({
    required bool isLive,
    LocatedRoom? location,
  }) async {
    final uid = _uid;
    if (uid == null) return;

    final prof = await _currentAsync();
    final payload = <String, dynamic>{
      'faculty_id': uid,
      'faculty_name': prof.name.isNotEmpty ? prof.name : prof.email,
      'department': prof.department,
      'building': isLive ? location?.building : null,
      'floor': isLive ? location?.floor : null,
      'room': isLive ? location?.room : null,
      'confidence': isLive ? (location?.confidence ?? 0.0) : 0.0,
      'is_live': isLive,
      'availability': prof.availability.label,
      'note': prof.note.isEmpty ? null : prof.note,
      'source_device': Platform.operatingSystem,
    };

    try {
      await _client
          .from(KnockSupabaseConfig.tableFacultyLocations)
          .upsert(payload, onConflict: 'faculty_id');
    } catch (_) {
      // Handle offline / transient network errors gracefully without crashing.
    }
  }

  void _ensureScanLoop(bool active) {
    if (!active) {
      _scanTimer?.cancel();
      _scanTimer = null;
      _debouncer.reset();
      _lastLocated = null;
      _lastScanFingerprint = null;
      _lastUpsertAt = null;
      unawaited(KnockForegroundService.stop());
      return;
    }

    unawaited(KnockForegroundService.start(roomText: _lastLocated?.room));
    if (_scanTimer != null) return;

    // Immediate first attempt + check every 1 second for fastest live updates.
    unawaited(_performScanAndLocate());
    _scanTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => unawaited(_performScanAndLocate()),
    );
  }

  String _fingerprintScans(List<ScannedAp> aps) {
    final sorted = aps.map((ap) => '${ap.bssid.toLowerCase()}:${ap.rssi}').toList()
      ..sort();
    return sorted.join('|');
  }

  Future<void> _performScanAndLocate() async {
    if (_scanning || !Platform.isAndroid || _uid == null) return;
    final prof = await _currentAsync();
    if (!prof.isSharing || prof.isPaused) {
      _ensureScanLoop(false);
      return;
    }

    _scanning = true;
    try {
      final canStart = await WiFiScan.instance.canStartScan();
      if (canStart == CanStartScan.yes) {
        await WiFiScan.instance.startScan();
      }
      final canGet = await WiFiScan.instance.canGetScannedResults();
      if (canGet != CanGetScannedResults.yes) return;

      final results = await WiFiScan.instance.getScannedResults();
      if (results.isEmpty) return;

      final now = _clock();
      final scanAps = results
          .map(
            (ap) => ScannedAp(
              bssid: ap.bssid,
              ssid: ap.ssid,
              rssi: ap.level,
              frequency: ap.frequency,
            ),
          )
          .toList(growable: false);

      final fingerprint = _fingerprintScans(scanAps);
      final scanChanged = fingerprint != _lastScanFingerprint;

      if (!scanChanged) {
        // Scan cache hasn't changed yet (Android Wi-Fi throttling). Keep the
        // live row fresh every second without hammering the locate_room RPC.
        final lastSent = _lastUpsertAt;
        if (_lastLocated != null &&
            (lastSent == null ||
                now.difference(lastSent) >= const Duration(seconds: 1))) {
          _lastUpsertAt = now;
          await _upsertRow(isLive: true, location: _lastLocated);
        }
        return;
      }

      _lastScanFingerprint = fingerprint;
      _recentScans.insert(0, ScanResult(timestamp: now, aps: scanAps));
      if (_recentScans.length > 10) {
        _recentScans.removeRange(10, _recentScans.length);
      }

      final rpcPayload = results
          .map(
            (ap) => <String, dynamic>{
              'ssid': ap.ssid,
              'bssid': ap.bssid,
              'rssi_dbm': ap.level,
            },
          )
          .toList(growable: false);

      final predicted =
          await _predictViaRpc(rpcPayload) ??
          await _predictOffline(scanAps, now.millisecondsSinceEpoch);
      if (predicted == null) return;

      // Push immediately whenever a fresh scan resolves a room (no 2-scan wait).
      final roomChanged =
          _lastLocated == null || !_lastLocated!.matchesRoom(predicted);
      _lastLocated = predicted;
      _lastUpsertAt = now;
      await _upsertRow(isLive: true, location: predicted);
      if (roomChanged) {
        await KnockForegroundService.start(roomText: predicted.room);
      }
    } catch (_) {
      // Handle Wi-Fi throttling / offline errors silently without crashing.
    } finally {
      _scanning = false;
    }
  }

  Future<LocatedRoom?> _predictViaRpc(
    List<Map<String, dynamic>> rpcPayload,
  ) async {
    try {
      final response = await _client
          .rpc(
            KnockSupabaseConfig.rpcLocateRoom,
            params: <String, dynamic>{'p_scans': rpcPayload},
          )
          .timeout(const Duration(seconds: 10));

      if (response is! List || response.isEmpty) return null;
      final row = response.first;
      if (row is! Map) return null;

      final building = (row['building'] as String? ?? '').trim();
      final floor = (row['floor'] as String? ?? '').trim();
      final room = (row['room'] as String? ?? '').trim();
      final confidence = (row['confidence'] as num?)?.toDouble() ?? 0.0;
      if (building.isEmpty || floor.isEmpty || room.isEmpty) return null;

      return LocatedRoom(
        building: building,
        floor: floor,
        room: room,
        confidence: confidence.clamp(0.0, 1.0),
      );
    } catch (_) {
      return null;
    }
  }

  Future<LocatedRoom?> _predictOffline(
    List<ScannedAp> scanAps,
    int timestampMs,
  ) async {
    var localizer = _localizer;
    if (localizer == null && !_localizerLoadAttempted) {
      _localizerLoadAttempted = true;
      try {
        localizer = await RoomLocalizer.loadAsset();
        _localizer = localizer;
      } catch (_) {
        return null;
      }
    }
    if (localizer == null) return null;

    final result = localizer.predictScannedAps(
      scanAps,
      timestampMs: timestampMs,
    );
    final match = result.topMatch;
    if (!result.hasMatch || match == null) return null;

    return LocatedRoom(
      building: match.building,
      floor: match.floor,
      room: match.room,
      confidence: match.score.clamp(0.0, 1.0),
    );
  }

  void dispose() {
    _scanTimer?.cancel();
    _scanTimer = null;
    _availabilitySyncTimer?.cancel();
    _availabilitySyncTimer = null;
  }

  @override
  Future<Professor> getMe() async {
    final prof = await _currentAsync();
    if (prof.isSharing && !prof.isPaused && _uid != null) {
      _ensureScanLoop(true);
    } else if (!prof.isSharing || prof.isPaused) {
      _ensureScanLoop(false);
    }
    return prof;
  }

  @override
  Future<Professor> setSharing(bool enabled) async {
    await _store.setSharingEnabled(enabled);
    if (enabled) {
      await _store.setPausedUntil(null);
      unawaited(_upsertRow(isLive: true, location: _lastLocated));
      _ensureScanLoop(true);
    } else {
      _ensureScanLoop(false);
      await _upsertRow(isLive: false);
    }
    return _currentAsync();
  }

  @override
  Future<Professor> setAvailability(Availability availability) async {
    await _store.setAvailability(availability);
    final prof = await _currentAsync();
    _availabilitySyncTimer?.cancel();
    if (_uid != null) {
      _availabilitySyncTimer = Timer(const Duration(milliseconds: 350), () {
        unawaited(() async {
          final latest = await _currentAsync();
          if (_uid == null) return;
          await _upsertRow(
            isLive: latest.isSharing && !latest.isPaused,
            location: _lastLocated,
          );
        }());
      });
    }
    return prof;
  }

  @override
  Future<Professor> setNote(String note) async {
    await _store.setNote(note.trim());
    final prof = await _currentAsync();
    if (_uid != null) {
      await _upsertRow(
        isLive: prof.isSharing && !prof.isPaused,
        location: _lastLocated,
      );
    }
    return prof;
  }

  @override
  Future<Professor> pauseSharing(Duration duration) async {
    await _store.setPausedUntil(_clock().add(duration));
    _ensureScanLoop(false);
    await _upsertRow(isLive: false);
    return _currentAsync();
  }

  @override
  Future<Professor> resumeSharing() async {
    await _store.setPausedUntil(null);
    await _store.setSharingEnabled(true);
    unawaited(_upsertRow(isLive: true, location: _lastLocated));
    _ensureScanLoop(true);
    return _currentAsync();
  }

  @override
  Future<void> deleteMyData() async {
    _ensureScanLoop(false);
    final uid = _uid;
    if (uid != null) {
      try {
        await _client
            .from(KnockSupabaseConfig.tableFacultyLocations)
            .delete()
            .eq('faculty_id', uid);
      } catch (_) {}
    }
    await _store.clearAll();
  }

  @override
  Future<void> signOut() async {
    _ensureScanLoop(false);
    await _upsertRow(isLive: false);
    await _store.clearAll();
    try {
      await _client.auth.signOut();
    } catch (_) {}
  }
}
