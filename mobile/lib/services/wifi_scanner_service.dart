import 'dart:async';

import 'package:wifi_scan/wifi_scan.dart';

import '../models/wifi_scan_record.dart';

/// Lightweight immutable representation of a scanned Wi-Fi AP so tests do not
/// depend on `WiFiAccessPoint`'s private constructor.
class ScannedAccessPoint {
  const ScannedAccessPoint({
    required this.ssid,
    required this.bssid,
    required this.rssiDbm,
    required this.freqMhz,
  });

  factory ScannedAccessPoint.fromWiFiAccessPoint(WiFiAccessPoint ap) =>
      ScannedAccessPoint(
        ssid: ap.ssid,
        bssid: ap.bssid,
        rssiDbm: ap.level,
        freqMhz: ap.frequency,
      );

  final String ssid;
  final String bssid;
  final int rssiDbm;
  final int freqMhz;
}

/// Abstract gateway wrapping `WiFiScan.instance` for deterministic testing.
abstract class WifiScanGateway {
  Future<CanStartScan> canStartScan({bool askPermissions = false});
  Future<bool> startScan();
  Future<CanGetScannedResults> canGetScannedResults({
    bool askPermissions = false,
  });
  Stream<List<ScannedAccessPoint>> get onScannedResultsAvailable;
  Future<List<ScannedAccessPoint>> getScannedResults();
}

/// Production [WifiScanGateway] backed by `WiFiScan.instance`.
class PluginWifiScanGateway implements WifiScanGateway {
  PluginWifiScanGateway({WiFiScan? plugin})
    : _plugin = plugin ?? WiFiScan.instance;

  final WiFiScan _plugin;

  @override
  Future<CanStartScan> canStartScan({bool askPermissions = false}) =>
      _plugin.canStartScan(askPermissions: askPermissions);

  @override
  Future<bool> startScan() => _plugin.startScan();

  @override
  Future<CanGetScannedResults> canGetScannedResults({
    bool askPermissions = false,
  }) => _plugin.canGetScannedResults(askPermissions: askPermissions);

  @override
  Stream<List<ScannedAccessPoint>> get onScannedResultsAvailable => _plugin
      .onScannedResultsAvailable
      .map(
        (list) => list
            .map(ScannedAccessPoint.fromWiFiAccessPoint)
            .toList(growable: false),
      );

  @override
  Future<List<ScannedAccessPoint>> getScannedResults() async {
    final results = await _plugin.getScannedResults();
    return results
        .map(ScannedAccessPoint.fromWiFiAccessPoint)
        .toList(growable: false);
  }
}

/// Tracks Android's foreground Wi-Fi scan throttling window (4 scans / 120s).
class ThrottleTracker {
  ThrottleTracker({
    this.maxScans = 4,
    this.window = const Duration(seconds: 120),
    this.osThrottleFallback = const Duration(seconds: 30),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final int maxScans;
  final Duration window;
  final Duration osThrottleFallback;
  final DateTime Function() _now;

  final List<DateTime> _timestamps = <DateTime>[];
  DateTime? _osCooldownUntil;

  void _prune(DateTime current) {
    final cutoff = current.subtract(window);
    _timestamps.removeWhere((t) => !t.isAfter(cutoff));
    if (_osCooldownUntil != null && !_osCooldownUntil!.isAfter(current)) {
      _osCooldownUntil = null;
    }
  }

  /// Records a scan trigger timestamp.
  void recordScan([DateTime? timestamp]) {
    final current = timestamp ?? _now();
    _prune(current);
    _timestamps.add(current);
  }

  /// Marks an OS-initiated throttle when `startScan()` fails or is rejected
  /// before the local counter reaches [maxScans] (e.g. after app restart).
  void markOsThrottled([Duration? duration, DateTime? timestamp]) {
    final current = timestamp ?? _now();
    _prune(current);
    final candidate = current.add(duration ?? osThrottleFallback);
    if (_osCooldownUntil == null || candidate.isAfter(_osCooldownUntil!)) {
      _osCooldownUntil = candidate;
    }
  }

  /// Returns the remaining wait duration before another scan should start.
  Duration cooldownRemaining([DateTime? timestamp]) {
    final current = timestamp ?? _now();
    _prune(current);

    var remaining = Duration.zero;

    if (_osCooldownUntil != null && _osCooldownUntil!.isAfter(current)) {
      remaining = _osCooldownUntil!.difference(current);
    }

    if (_timestamps.length >= maxScans) {
      final oldestInWindow = _timestamps.first;
      final windowEnd = oldestInWindow.add(window);
      if (windowEnd.isAfter(current)) {
        final windowRemaining = windowEnd.difference(current);
        if (windowRemaining > remaining) {
          remaining = windowRemaining;
        }
      }
    }

    return remaining;
  }

  /// True when another scan may be triggered immediately.
  bool get canScanNow => cooldownRemaining() == Duration.zero;

  /// Number of recorded scans inside the active sliding window.
  int get recentScanCount {
    _prune(_now());
    return _timestamps.length;
  }

  void reset() {
    _timestamps.clear();
    _osCooldownUntil = null;
  }
}

enum ScanOutcomeStatus {
  success,
  throttled,
  permissionError,
  timeout,
  failed,
  cancelled,
}

/// Typed outcome returned by [WifiScannerService.scan].
class ScanOutcome {
  const ScanOutcome({
    required this.status,
    required this.records,
    required this.summary,
    required this.scanIds,
    this.cooldownRemaining = Duration.zero,
    this.errorMessage,
    this.wasStaleCache = false,
  });

  factory ScanOutcome.success({
    required List<WifiScanRecord> records,
    required List<String> scanIds,
    ScanSummary? latestSummary,
  }) => ScanOutcome(
    status: ScanOutcomeStatus.success,
    records: List<WifiScanRecord>.unmodifiable(records),
    summary: latestSummary ?? ScanSummary.fromRecords(records),
    scanIds: List<String>.unmodifiable(scanIds),
  );

  factory ScanOutcome.throttled({
    required Duration cooldownRemaining,
    String message = WifiScannerService.throttleTip,
    List<WifiScanRecord> partialRecords = const <WifiScanRecord>[],
    List<String> scanIds = const <String>[],
    ScanSummary? latestSummary,
  }) => ScanOutcome(
    status: ScanOutcomeStatus.throttled,
    records: List<WifiScanRecord>.unmodifiable(partialRecords),
    summary:
        latestSummary ??
        (partialRecords.isEmpty
            ? ScanSummary.empty
            : ScanSummary.fromRecords(partialRecords)),
    scanIds: List<String>.unmodifiable(scanIds),
    cooldownRemaining: cooldownRemaining,
    errorMessage: message,
  );

  factory ScanOutcome.permissionError(String message) => ScanOutcome(
    status: ScanOutcomeStatus.permissionError,
    records: const <WifiScanRecord>[],
    summary: ScanSummary.empty,
    scanIds: const <String>[],
    errorMessage: message,
  );

  factory ScanOutcome.timeout({
    String message = 'Scan timed out. Try again.',
    List<WifiScanRecord> partialRecords = const <WifiScanRecord>[],
    List<String> scanIds = const <String>[],
    bool wasStaleCache = false,
  }) => ScanOutcome(
    status: ScanOutcomeStatus.timeout,
    records: List<WifiScanRecord>.unmodifiable(partialRecords),
    summary: partialRecords.isEmpty
        ? ScanSummary.empty
        : ScanSummary.fromRecords(partialRecords),
    scanIds: List<String>.unmodifiable(scanIds),
    errorMessage: message,
    wasStaleCache: wasStaleCache,
  );

  factory ScanOutcome.failed(
    String message, {
    List<WifiScanRecord> partialRecords = const <WifiScanRecord>[],
    List<String> scanIds = const <String>[],
  }) => ScanOutcome(
    status: ScanOutcomeStatus.failed,
    records: List<WifiScanRecord>.unmodifiable(partialRecords),
    summary: partialRecords.isEmpty
        ? ScanSummary.empty
        : ScanSummary.fromRecords(partialRecords),
    scanIds: List<String>.unmodifiable(scanIds),
    errorMessage: message,
  );

  factory ScanOutcome.cancelled({
    List<WifiScanRecord> partialRecords = const <WifiScanRecord>[],
    List<String> scanIds = const <String>[],
  }) => ScanOutcome(
    status: ScanOutcomeStatus.cancelled,
    records: List<WifiScanRecord>.unmodifiable(partialRecords),
    summary: partialRecords.isEmpty
        ? ScanSummary.empty
        : ScanSummary.fromRecords(partialRecords),
    scanIds: List<String>.unmodifiable(scanIds),
  );

  final ScanOutcomeStatus status;
  final List<WifiScanRecord> records;
  final ScanSummary summary;
  final List<String> scanIds;
  final Duration cooldownRemaining;
  final String? errorMessage;
  final bool wasStaleCache;

  bool get isSuccess => status == ScanOutcomeStatus.success;
}

/// Fresh-scan Wi-Fi pipeline with strict cache rejection and burst support.
///
/// Guarantees:
/// - Subscribes to `onScannedResultsAvailable` BEFORE calling `startScan()`.
/// - Calls `getScannedResults()` ONLY after a fresh availability event arrives.
/// - Cancels subscriptions cleanly in `finally` / `cancelActiveScan()` / `dispose()`.
/// - Tracks Android 4-scans / 120s throttling via [throttleTracker].
class WifiScannerService {
  WifiScannerService({
    WifiScanGateway? gateway,
    ThrottleTracker? throttleTracker,
    this.scanTimeout = const Duration(seconds: 15),
    this.burstSpacing = const Duration(milliseconds: 3500),
    this.staleRetryDelay = const Duration(seconds: 4),
    this.maxStaleRetries = 3,
    this.cooldownTick = const Duration(seconds: 1),
    this.rejectPreScanCache = false,
    DateTime Function()? now,
    String Function()? idGenerator,
  }) : _gateway = gateway ?? PluginWifiScanGateway(),
       _now = now ?? DateTime.now,
       // ignore: prefer_initializing_formals
       _idGenerator = idGenerator,
       throttleTracker =
           throttleTracker ?? ThrottleTracker(now: now ?? DateTime.now);

  /// Exact short tip from `.planning/SPEC.md` and `.planning/UI-SPEC.md`.
  static const String throttleTip = 'Developer Options -> Wi-Fi scan throttling';

  /// Deterministic `(bssid, rssi)` fingerprint used to reject stale Android
  /// scan caches emitted before a new hardware radio sweep completes.
  static String fingerprintOf(List<ScannedAccessPoint> accessPoints) {
    final entries = accessPoints
        .map((ap) => '${ap.bssid.trim().toLowerCase()}=${ap.rssiDbm}')
        .toList()
      ..sort();
    return entries.join(',');
  }

  final WifiScanGateway _gateway;
  final ThrottleTracker throttleTracker;
  final Duration scanTimeout;
  final Duration burstSpacing;
  final Duration staleRetryDelay;
  final int maxStaleRetries;
  final Duration cooldownTick;
  final bool rejectPreScanCache;
  final DateTime Function() _now;
  final String Function()? _idGenerator;

  int _scanCounter = 0;
  bool _disposed = false;
  bool _cancelRequested = false;
  String? _lastCompletedFingerprint;
  StreamSubscription<List<ScannedAccessPoint>>? _activeSubscription;
  Completer<void>? _activeCompleter;

  String _nextScanId(DateTime timestamp) {
    final custom = _idGenerator;
    if (custom != null) return custom();
    _scanCounter++;
    return 's_${timestamp.millisecondsSinceEpoch}_$_scanCounter';
  }

  /// Captures `1` or `3` sequential fresh Wi-Fi scans.
  ///
  /// Each completed scan in a burst gets its own unique `scan_id` per
  /// `.planning/SPEC.md` and is delivered immediately via [onScanComplete]
  /// so callers can persist each step safely before starting the next.
  Future<ScanOutcome> scan({
    required String deviceModel,
    required String building,
    required String floor,
    required String room,
    required String spot,
    int burstCount = 1,
    bool waitForThrottle = false,
    void Function(int step, int total)? onProgress,
    void Function(int step, int total, Duration remaining)? onWaitingCooldown,
    Future<void> Function(List<WifiScanRecord> scanRecords, int step, int total)?
    onScanComplete,
  }) async {
    if (_disposed) {
      return ScanOutcome.cancelled();
    }
    _cancelRequested = false;

    final total = burstCount == 3 ? 3 : 1;
    final allRecords = <WifiScanRecord>[];
    final scanIds = <String>[];
    ScanSummary latestSummary = ScanSummary.empty;

    for (var step = 1; step <= total; step++) {
      if (_disposed || _cancelRequested) {
        return ScanOutcome.cancelled(
          partialRecords: allRecords,
          scanIds: scanIds,
        );
      }

      onProgress?.call(step, total);

      var staleRetries = 0;
      late ScanOutcome outcome;
      while (true) {
        if (_disposed || _cancelRequested) {
          return ScanOutcome.cancelled(
            partialRecords: allRecords,
            scanIds: scanIds,
          );
        }

        outcome = await _captureSingleFreshScan(
          deviceModel: deviceModel,
          building: building,
          floor: floor,
          room: room,
          spot: spot,
        );

        if (outcome.isSuccess) break;

        if (waitForThrottle && outcome.status == ScanOutcomeStatus.throttled) {
          final waited = await _waitForCooldown(
            outcome.cooldownRemaining,
            step: step,
            total: total,
            onWaitingCooldown: onWaitingCooldown,
          );
          if (!waited) {
            return ScanOutcome.cancelled(
              partialRecords: allRecords,
              scanIds: scanIds,
            );
          }
          onProgress?.call(step, total);
          continue;
        }

        if (waitForThrottle &&
            outcome.status == ScanOutcomeStatus.timeout &&
            outcome.wasStaleCache &&
            staleRetries < maxStaleRetries) {
          staleRetries++;
          if (staleRetryDelay > Duration.zero) {
            final waited = await _waitForCooldown(
              staleRetryDelay,
              step: step,
              total: total,
              onWaitingCooldown: onWaitingCooldown,
            );
            if (!waited) {
              return ScanOutcome.cancelled(
                partialRecords: allRecords,
                scanIds: scanIds,
              );
            }
          }
          onProgress?.call(step, total);
          continue;
        }

        return ScanOutcome(
          status: outcome.status,
          records: List<WifiScanRecord>.unmodifiable(allRecords),
          summary: latestSummary,
          scanIds: List<String>.unmodifiable(scanIds),
          cooldownRemaining: outcome.cooldownRemaining,
          errorMessage: outcome.errorMessage,
          wasStaleCache: outcome.wasStaleCache,
        );
      }

      allRecords.addAll(outcome.records);
      scanIds.addAll(outcome.scanIds);
      latestSummary = outcome.summary;

      if (onScanComplete != null) {
        await onScanComplete(outcome.records, step, total);
      }

      if (step < total && burstSpacing > Duration.zero) {
        await Future<void>.delayed(burstSpacing);
      }
    }

    return ScanOutcome.success(
      records: allRecords,
      scanIds: scanIds,
      latestSummary: latestSummary,
    );
  }

  Future<bool> _waitForCooldown(
    Duration duration, {
    required int step,
    required int total,
    void Function(int step, int total, Duration remaining)? onWaitingCooldown,
  }) async {
    var remaining = duration;
    final tick = cooldownTick <= Duration.zero
        ? const Duration(milliseconds: 50)
        : cooldownTick;
    while (remaining > Duration.zero) {
      if (_disposed || _cancelRequested) return false;
      onWaitingCooldown?.call(step, total, remaining);
      final sleepFor = remaining < tick ? remaining : tick;
      await Future<void>.delayed(sleepFor);
      remaining -= sleepFor;
    }
    return !_disposed && !_cancelRequested;
  }

  Future<ScanOutcome> _captureSingleFreshScan({
    required String deviceModel,
    required String building,
    required String floor,
    required String room,
    required String spot,
  }) async {
    final cooldown = throttleTracker.cooldownRemaining();
    if (cooldown > Duration.zero) {
      return ScanOutcome.throttled(cooldownRemaining: cooldown);
    }

    final CanStartScan canStart;
    final CanGetScannedResults canGet;
    try {
      canStart = await _gateway.canStartScan(askPermissions: false);
      canGet = await _gateway.canGetScannedResults(askPermissions: false);
    } catch (_) {
      return ScanOutcome.failed('Scan failed. Try again.');
    }

    final startGateError = _mapCanStartScan(canStart);
    if (startGateError != null) return startGateError;

    final getGateError = _mapCanGetResults(canGet);
    if (getGateError != null) return getGateError;

    String? baselineFp;
    if (rejectPreScanCache) {
      try {
        final preScan = await _gateway.getScannedResults();
        if (preScan.isNotEmpty) {
          baselineFp = fingerprintOf(preScan);
        }
      } catch (_) {
        // Best-effort baseline; continue if cached read is unavailable.
      }
    }

    var freshEvent = Completer<void>();
    _activeCompleter = freshEvent;

    StreamSubscription<List<ScannedAccessPoint>>? subscription;
    var startScanCalled = false;
    var sawStaleEmission = false;
    try {
      // Subscribe BEFORE startScan() so the fresh event cannot be missed,
      // while ignoring any pre-trigger replay emitted before startScan().
      subscription = _gateway.onScannedResultsAvailable.listen(
        (_) {
          if (!startScanCalled) return;
          if (!freshEvent.isCompleted) {
            freshEvent.complete();
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!startScanCalled) return;
          if (!freshEvent.isCompleted) {
            freshEvent.completeError(error, stackTrace);
          }
        },
      );
      _activeSubscription = subscription;

      final triggerTime = _now();
      startScanCalled = true;
      final started = await _gateway.startScan();
      if (!started) {
        throttleTracker.markOsThrottled(null, triggerTime);
        return ScanOutcome.throttled(
          cooldownRemaining: throttleTracker.cooldownRemaining(triggerTime),
        );
      }

      throttleTracker.recordScan(triggerTime);

      if (_disposed || _cancelRequested) {
        return ScanOutcome.cancelled();
      }

      // Wait strictly for a genuinely fresh scan; reject stale cached copies
      // matching either the pre-scan cache or the previous completed scan.
      final elapsed = Stopwatch()..start();
      List<ScannedAccessPoint> accessPoints;
      while (true) {
        final remaining = scanTimeout - elapsed.elapsed;
        if (remaining <= Duration.zero) {
          throw TimeoutException('Scan timed out.');
        }

        await freshEvent.future.timeout(remaining);

        if (_disposed || _cancelRequested) {
          return ScanOutcome.cancelled();
        }

        final candidate = await _gateway.getScannedResults();
        if (_disposed || _cancelRequested) {
          return ScanOutcome.cancelled();
        }

        final fp = fingerprintOf(candidate);
        final isStale = candidate.isNotEmpty &&
            ((baselineFp != null && fp == baselineFp) ||
                (_lastCompletedFingerprint != null &&
                    fp == _lastCompletedFingerprint));
        if (!isStale) {
          accessPoints = candidate;
          if (candidate.isNotEmpty) {
            _lastCompletedFingerprint = fp;
          }
          break;
        }

        sawStaleEmission = true;
        freshEvent = Completer<void>();
        _activeCompleter = freshEvent;
      }
      final timestamp = _now();
      final scanId = _nextScanId(timestamp);
      final timestampMs = timestamp.millisecondsSinceEpoch;
      final cleanBuilding = building.trim();
      final cleanFloor = floor.trim();
      final cleanRoom = room.trim();
      final cleanSpot = spot.trim();

      final records = accessPoints
          .map(
            (ap) => WifiScanRecord(
              scanId: scanId,
              timestampMs: timestampMs,
              deviceModel: deviceModel,
              building: cleanBuilding,
              floor: cleanFloor,
              room: cleanRoom,
              spot: cleanSpot,
              ssid: ap.ssid,
              bssid: ap.bssid,
              rssiDbm: ap.rssiDbm,
              freqMhz: ap.freqMhz,
            ),
          )
          .toList(growable: false);

      return ScanOutcome.success(
        records: records,
        scanIds: <String>[scanId],
        latestSummary: ScanSummary.fromRecords(records, scanId: scanId),
      );
    } on TimeoutException {
      if (_disposed || _cancelRequested) {
        return ScanOutcome.cancelled();
      }
      return ScanOutcome.timeout(
        message: sawStaleEmission
            ? 'Cached scan skipped — turn off Wi-Fi scan throttling.'
            : 'Scan timed out. Try again.',
        wasStaleCache: sawStaleEmission,
      );
    } catch (_) {
      if (_disposed || _cancelRequested) {
        return ScanOutcome.cancelled();
      }
      return ScanOutcome.failed('Scan failed. Try again.');
    } finally {
      if (identical(_activeSubscription, subscription)) {
        _activeSubscription = null;
      }
      if (identical(_activeCompleter, freshEvent)) {
        _activeCompleter = null;
      }
      await subscription?.cancel();
    }
  }

  ScanOutcome? _mapCanStartScan(CanStartScan status) {
    switch (status) {
      case CanStartScan.yes:
        return null;
      case CanStartScan.noLocationPermissionRequired:
      case CanStartScan.noLocationPermissionDenied:
      case CanStartScan.noLocationPermissionUpgradeAccuracy:
        return ScanOutcome.permissionError('Location access needed');
      case CanStartScan.noLocationServiceDisabled:
        return ScanOutcome.permissionError('Location is off');
      case CanStartScan.notSupported:
        return ScanOutcome.failed('Wi-Fi scan not supported.');
      case CanStartScan.failed:
        throttleTracker.markOsThrottled();
        return ScanOutcome.throttled(
          cooldownRemaining: throttleTracker.cooldownRemaining(),
        );
    }
  }

  ScanOutcome? _mapCanGetResults(CanGetScannedResults status) {
    switch (status) {
      case CanGetScannedResults.yes:
        return null;
      case CanGetScannedResults.noLocationPermissionRequired:
      case CanGetScannedResults.noLocationPermissionDenied:
      case CanGetScannedResults.noLocationPermissionUpgradeAccuracy:
        return ScanOutcome.permissionError('Location access needed');
      case CanGetScannedResults.noLocationServiceDisabled:
        return ScanOutcome.permissionError('Location is off');
      case CanGetScannedResults.notSupported:
        return ScanOutcome.failed('Wi-Fi scan not supported.');
    }
  }

  /// Cancels any active scan or burst sequence immediately.
  Future<void> cancelActiveScan() async {
    _cancelRequested = true;
    final sub = _activeSubscription;
    _activeSubscription = null;
    await sub?.cancel();
    final completer = _activeCompleter;
    _activeCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.completeError(const _ScanCancelledException());
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    await cancelActiveScan();
  }
}

class _ScanCancelledException implements Exception {
  const _ScanCancelledException();
}
