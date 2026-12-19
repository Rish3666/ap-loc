import 'dart:async';

import 'package:campus_mapper/services/wifi_scanner_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wifi_scan/wifi_scan.dart';

class _FakeWifiScanGateway implements WifiScanGateway {
  _FakeWifiScanGateway();

  CanStartScan canStartResult = CanStartScan.yes;
  CanGetScannedResults canGetResult = CanGetScannedResults.yes;
  bool startScanResult = true;
  bool throwOnCanStart = false;
  bool autoEmitAfterStart = true;
  bool emitOnListen = false;
  Duration? emitDelay;
  List<ScannedAccessPoint> nextResults = const <ScannedAccessPoint>[];
  List<List<ScannedAccessPoint>>? resultsQueue;

  final List<String> callLog = <String>[];
  int startScanCount = 0;
  int getResultsCount = 0;
  bool hasActiveListener = false;

  late final StreamController<List<ScannedAccessPoint>> _controller =
      StreamController<List<ScannedAccessPoint>>.broadcast(
        sync: true,
        onListen: () {
          hasActiveListener = true;
          callLog.add('listen');
          if (emitOnListen) {
            _controller.add(nextResults);
          }
        },
        onCancel: () {
          hasActiveListener = false;
          callLog.add('cancel');
        },
      );

  @override
  Future<CanStartScan> canStartScan({bool askPermissions = false}) async {
    callLog.add('canStartScan');
    if (throwOnCanStart) {
      throw StateError('platform error');
    }
    return canStartResult;
  }

  @override
  Future<CanGetScannedResults> canGetScannedResults({
    bool askPermissions = false,
  }) async {
    callLog.add('canGetScannedResults');
    return canGetResult;
  }

  @override
  Stream<List<ScannedAccessPoint>> get onScannedResultsAvailable =>
      _controller.stream;

  @override
  Future<bool> startScan() async {
    callLog.add('startScan');
    expect(
      hasActiveListener,
      isTrue,
      reason: 'must subscribe to onScannedResultsAvailable before startScan()',
    );
    startScanCount++;
    if (startScanResult && autoEmitAfterStart) {
      final results = _dequeueResults();
      if (emitDelay != null) {
        unawaited(
          Future<void>.delayed(emitDelay!, () {
            if (!_controller.isClosed) {
              _controller.add(results);
            }
          }),
        );
      } else {
        scheduleMicrotask(() {
          if (!_controller.isClosed) {
            _controller.add(results);
          }
        });
      }
    }
    return startScanResult;
  }

  @override
  Future<List<ScannedAccessPoint>> getScannedResults() async {
    callLog.add('getScannedResults');
    getResultsCount++;
    return _dequeueResults(peek: false, fallback: nextResults);
  }

  void emitFreshResults([List<ScannedAccessPoint>? results]) {
    callLog.add('emit');
    _controller.add(results ?? nextResults);
  }

  List<ScannedAccessPoint> _dequeueResults({
    bool peek = true,
    List<ScannedAccessPoint>? fallback,
  }) {
    final queue = resultsQueue;
    if (queue != null && queue.isNotEmpty) {
      return peek ? queue.first : queue.removeAt(0);
    }
    return fallback ?? nextResults;
  }

  Future<void> close() => _controller.close();
}

void main() {
  group('ThrottleTracker', () {
    test('allows 4 scans within 120s, computes cooldown, and recovers after window', () {
      var now = DateTime.utc(2026, 12, 18, 12, 0, 0);
      final tracker = ThrottleTracker(now: () => now);

      expect(tracker.canScanNow, isTrue);
      expect(tracker.recentScanCount, 0);

      tracker.recordScan(); // t=0s
      now = now.add(const Duration(seconds: 10));
      tracker.recordScan(); // t=10s
      now = now.add(const Duration(seconds: 10));
      tracker.recordScan(); // t=20s
      expect(tracker.canScanNow, isTrue);
      expect(tracker.recentScanCount, 3);

      now = now.add(const Duration(seconds: 10));
      tracker.recordScan(); // t=30s (4th scan)
      expect(tracker.canScanNow, isFalse);
      expect(tracker.recentScanCount, 4);
      expect(tracker.cooldownRemaining(), const Duration(seconds: 90));

      now = now.add(const Duration(seconds: 20)); // t=50s
      expect(tracker.cooldownRemaining(), const Duration(seconds: 70));

      // At t=120s the oldest scan (t=0s) expires from the 120s window.
      now = now.add(const Duration(seconds: 70));
      expect(tracker.canScanNow, isTrue);
      expect(tracker.cooldownRemaining(), Duration.zero);
      expect(tracker.recentScanCount, 3);
    });

    test('handles markOsThrottled with fallback, extension, and expiry', () {
      var now = DateTime.utc(2026, 12, 18, 12, 0, 0);
      final tracker = ThrottleTracker(
        osThrottleFallback: const Duration(seconds: 30),
        now: () => now,
      );

      tracker.markOsThrottled();
      expect(tracker.canScanNow, isFalse);
      expect(tracker.cooldownRemaining(), const Duration(seconds: 30));

      // Shorter candidate must not shorten existing cooldown.
      tracker.markOsThrottled(const Duration(seconds: 10));
      expect(tracker.cooldownRemaining(), const Duration(seconds: 30));

      // Longer candidate extends cooldown.
      tracker.markOsThrottled(const Duration(seconds: 45));
      expect(tracker.cooldownRemaining(), const Duration(seconds: 45));

      now = now.add(const Duration(seconds: 45));
      expect(tracker.canScanNow, isTrue);
      expect(tracker.cooldownRemaining(), Duration.zero);
    });

    test('reset clears timestamps and OS throttle', () {
      final now = DateTime.utc(2026, 12, 18, 12, 0, 0);
      final tracker = ThrottleTracker(now: () => now);
      for (var i = 0; i < 4; i++) {
        tracker.recordScan();
      }
      tracker.markOsThrottled(const Duration(seconds: 60));
      expect(tracker.canScanNow, isFalse);

      tracker.reset();
      expect(tracker.canScanNow, isTrue);
      expect(tracker.recentScanCount, 0);
    });
  });

  group('WifiScannerService', () {
    late _FakeWifiScanGateway gateway;
    late DateTime now;
    late int nextId;
    late WifiScannerService service;

    setUp(() {
      gateway = _FakeWifiScanGateway();
      now = DateTime.utc(2026, 12, 18, 12, 0, 0);
      nextId = 0;
      service = WifiScannerService(
        gateway: gateway,
        scanTimeout: const Duration(milliseconds: 120),
        burstSpacing: Duration.zero,
        now: () => now,
        idGenerator: () {
          nextId++;
          return 'scan_$nextId';
        },
      );
    });

    tearDown(() async {
      await service.dispose();
      await gateway.close();
    });

    test('subscribes before startScan and reads results only after fresh event', () async {
      gateway.autoEmitAfterStart = false;
      gateway.nextResults = const <ScannedAccessPoint>[
        ScannedAccessPoint(
          ssid: 'Campus5G',
          bssid: 'A4:2B:8C:11:22:33',
          rssiDbm: -55,
          freqMhz: 5180,
        ),
        ScannedAccessPoint(
          ssid: '',
          bssid: '11:22:33:44:55:66',
          rssiDbm: -71,
          freqMhz: 2437,
        ),
      ];

      final future = service.scan(
        deviceModel: 'Pixel 8',
        building: ' ENG ',
        floor: ' 2 ',
        room: ' 204 ',
        spot: ' center ',
      );

      // Give startScan() time to complete while no fresh event has arrived yet.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(gateway.startScanCount, 1);
      expect(gateway.getResultsCount, 0);

      gateway.emitFreshResults();
      final outcome = await future;

      expect(outcome.isSuccess, isTrue);
      expect(outcome.status, ScanOutcomeStatus.success);
      expect(outcome.scanIds, <String>['scan_1']);
      expect(outcome.records.length, 2);
      expect(outcome.records.first.building, 'ENG');
      expect(outcome.records.first.floor, '2');
      expect(outcome.records.first.room, '204');
      expect(outcome.records.first.spot, 'center');
      expect(outcome.records.first.deviceModel, 'Pixel 8');
      expect(outcome.records.first.timestampMs, now.millisecondsSinceEpoch);
      expect(outcome.records[1].ssid, isEmpty);
      expect(gateway.hasActiveListener, isFalse);

      final listenIdx = gateway.callLog.indexOf('listen');
      final startIdx = gateway.callLog.indexOf('startScan');
      final emitIdx = gateway.callLog.indexOf('emit');
      final getIdx = gateway.callLog.indexOf('getScannedResults');
      expect(listenIdx, lessThan(startIdx));
      expect(startIdx, lessThan(emitIdx));
      expect(emitIdx, lessThan(getIdx));
    });

    test('returns throttled when canStartScan reports CanStartScan.failed', () async {
      gateway.canStartResult = CanStartScan.failed;
      final outcome = await service.scan(
        deviceModel: 'Pixel 8',
        building: 'ENG',
        floor: '1',
        room: '101',
        spot: '',
      );

      expect(outcome.status, ScanOutcomeStatus.throttled);
      expect(outcome.cooldownRemaining, greaterThan(Duration.zero));
      expect(outcome.errorMessage, WifiScannerService.throttleTip);
      expect(gateway.startScanCount, 0);
    });

    test('returns throttled when startScan returns false or local tracker is full', () async {
      gateway.startScanResult = false;
      final osOutcome = await service.scan(
        deviceModel: 'Pixel 8',
        building: 'ENG',
        floor: '1',
        room: '101',
        spot: '',
      );
      expect(osOutcome.status, ScanOutcomeStatus.throttled);
      expect(osOutcome.cooldownRemaining, const Duration(seconds: 30));

      // While in cooldown, service short-circuits without calling startScan again.
      gateway.startScanResult = true;
      final blockedOutcome = await service.scan(
        deviceModel: 'Pixel 8',
        building: 'ENG',
        floor: '1',
        room: '101',
        spot: '',
      );
      expect(blockedOutcome.status, ScanOutcomeStatus.throttled);
      expect(gateway.startScanCount, 1);
    });

    test('maps permission and location-off gates to permissionError', () async {
      gateway.canStartResult = CanStartScan.noLocationServiceDisabled;
      final offOutcome = await service.scan(
        deviceModel: 'Pixel 8',
        building: 'ENG',
        floor: '1',
        room: '101',
        spot: '',
      );
      expect(offOutcome.status, ScanOutcomeStatus.permissionError);
      expect(offOutcome.errorMessage, 'Location is off');

      gateway.canStartResult = CanStartScan.yes;
      gateway.canGetResult = CanGetScannedResults.noLocationPermissionDenied;
      final deniedOutcome = await service.scan(
        deviceModel: 'Pixel 8',
        building: 'ENG',
        floor: '1',
        room: '101',
        spot: '',
      );
      expect(deniedOutcome.status, ScanOutcomeStatus.permissionError);
      expect(deniedOutcome.errorMessage, 'Location access needed');
    });

    test('supports 3x burst with distinct scan_ids and per-step callbacks', () async {
      gateway.resultsQueue = <List<ScannedAccessPoint>>[
        const <ScannedAccessPoint>[
          ScannedAccessPoint(
            ssid: 'NetA',
            bssid: 'AA:00:00:00:00:01',
            rssiDbm: -60,
            freqMhz: 5180,
          ),
        ],
        const <ScannedAccessPoint>[
          ScannedAccessPoint(
            ssid: 'NetB',
            bssid: 'BB:00:00:00:00:02',
            rssiDbm: -55,
            freqMhz: 5200,
          ),
        ],
        const <ScannedAccessPoint>[
          ScannedAccessPoint(
            ssid: 'NetC',
            bssid: 'CC:00:00:00:00:03',
            rssiDbm: -50,
            freqMhz: 5220,
          ),
        ],
      ];

      final progress = <String>[];
      final completedScanIds = <String>[];

      final outcome = await service.scan(
        deviceModel: 'Pixel 8',
        building: 'LIB',
        floor: '3',
        room: '301',
        spot: 'door',
        burstCount: 3,
        onProgress: (step, total) => progress.add('$step/$total'),
        onScanComplete: (records, step, total) async {
          completedScanIds.add(records.first.scanId);
        },
      );

      expect(outcome.isSuccess, isTrue);
      expect(outcome.scanIds, <String>['scan_1', 'scan_2', 'scan_3']);
      expect(outcome.scanIds.toSet().length, 3);
      expect(outcome.records.length, 3);
      expect(progress, <String>['1/3', '2/3', '3/3']);
      expect(completedScanIds, <String>['scan_1', 'scan_2', 'scan_3']);
      expect(outcome.summary.scanId, 'scan_3');
      expect(outcome.summary.strongest5Ghz?.ssid, 'NetC');
    });

    test('handles timeout cleanly, never reads stale cache, and cancels stream subscription', () async {
      gateway.autoEmitAfterStart = false;
      gateway.nextResults = const <ScannedAccessPoint>[
        ScannedAccessPoint(
          ssid: 'StaleCachedAP',
          bssid: 'DE:AD:00:00:00:01',
          rssiDbm: -40,
          freqMhz: 5180,
        ),
      ];

      // Pre-event emitted before scan starts must not satisfy the fresh scan.
      gateway.emitFreshResults(gateway.nextResults);

      final outcome = await service.scan(
        deviceModel: 'Pixel 8',
        building: 'ENG',
        floor: '1',
        room: '101',
        spot: '',
      );

      expect(outcome.status, ScanOutcomeStatus.timeout);
      expect(outcome.records, isEmpty);
      expect(outcome.errorMessage, 'Scan timed out. Try again.');
      expect(gateway.getResultsCount, 0);
      expect(gateway.hasActiveListener, isFalse);
    });

    test('ignores synchronous stale replay emitted during listen before startScan()', () async {
      gateway.autoEmitAfterStart = false;
      gateway.emitOnListen = true;
      gateway.nextResults = const <ScannedAccessPoint>[
        ScannedAccessPoint(
          ssid: 'StaleReplay',
          bssid: 'DE:AD:00:00:00:01',
          rssiDbm: -42,
          freqMhz: 5180,
        ),
      ];

      final outcome = await service.scan(
        deviceModel: 'Pixel 8',
        building: 'ENG',
        floor: '1',
        room: '101',
        spot: '',
      );

      expect(outcome.status, ScanOutcomeStatus.timeout);
      expect(gateway.getResultsCount, 0);
      expect(outcome.records, isEmpty);
      expect(gateway.hasActiveListener, isFalse);
    });

    test('enforces 4 scans / 120s cooldown end-to-end and re-enables at 0s', () async {
      for (var i = 0; i < 4; i++) {
        final outcome = await service.scan(
          deviceModel: 'Pixel 8',
          building: 'ENG',
          floor: '1',
          room: '101',
          spot: '',
        );
        expect(outcome.isSuccess, isTrue);
        now = now.add(const Duration(seconds: 10));
      }

      // At t=40s, 4 scans occurred inside 120s window -> 80s remaining.
      final throttled = await service.scan(
        deviceModel: 'Pixel 8',
        building: 'ENG',
        floor: '1',
        room: '101',
        spot: '',
      );
      expect(throttled.status, ScanOutcomeStatus.throttled);
      expect(throttled.cooldownRemaining, const Duration(seconds: 80));
      expect(throttled.errorMessage, WifiScannerService.throttleTip);
      expect(gateway.startScanCount, 4);

      // Advance to t=120s (oldest scan expires) -> scan succeeds again.
      now = now.add(const Duration(seconds: 80));
      final recovered = await service.scan(
        deviceModel: 'Pixel 8',
        building: 'ENG',
        floor: '1',
        room: '101',
        spot: '',
      );
      expect(recovered.isSuccess, isTrue);
      expect(gateway.startScanCount, 5);
    });

    test('3x burst cancels cleanly on mid-burst throttle and keeps completed scans', () async {
      gateway.resultsQueue = <List<ScannedAccessPoint>>[
        const <ScannedAccessPoint>[
          ScannedAccessPoint(
            ssid: 'First',
            bssid: 'AA:00:00:00:00:01',
            rssiDbm: -55,
            freqMhz: 5180,
          ),
        ],
      ];

      // Pre-record 3 scans so step 1 succeeds (4th scan) and step 2 hits cooldown.
      service.throttleTracker.recordScan(now);
      service.throttleTracker.recordScan(now);
      service.throttleTracker.recordScan(now);

      final persistedIds = <String>[];
      final outcome = await service.scan(
        deviceModel: 'Pixel 8',
        building: 'ENG',
        floor: '2',
        room: '204',
        spot: '',
        burstCount: 3,
        onScanComplete: (records, step, total) async {
          persistedIds.add(records.first.scanId);
        },
      );

      expect(outcome.status, ScanOutcomeStatus.throttled);
      expect(outcome.cooldownRemaining, greaterThan(Duration.zero));
      expect(outcome.errorMessage, WifiScannerService.throttleTip);
      expect(outcome.scanIds, <String>['scan_1']);
      expect(persistedIds, <String>['scan_1']);
      expect(outcome.records.length, 1);
      expect(gateway.startScanCount, 1);
    });

    test('3x burst cancels cleanly on dispose mid-burst', () async {
      gateway.autoEmitAfterStart = false;
      gateway.nextResults = const <ScannedAccessPoint>[
        ScannedAccessPoint(
          ssid: 'Step1',
          bssid: 'AA:00:00:00:00:01',
          rssiDbm: -60,
          freqMhz: 5180,
        ),
      ];
      final completed = <String>[];
      final future = service.scan(
        deviceModel: 'Pixel 8',
        building: 'ENG',
        floor: '2',
        room: '204',
        spot: '',
        burstCount: 3,
        onScanComplete: (records, step, total) async {
          completed.add(records.first.scanId);
        },
      );

      await Future<void>.delayed(const Duration(milliseconds: 20));
      gateway.emitFreshResults();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      // Step 2 is now waiting for fresh event.
      expect(gateway.startScanCount, 2);
      expect(gateway.hasActiveListener, isTrue);

      await service.dispose();

      final outcome = await future;
      expect(outcome.status, ScanOutcomeStatus.cancelled);
      expect(completed, <String>['scan_1']);
      expect(outcome.scanIds, <String>['scan_1']);
      expect(gateway.hasActiveListener, isFalse);
    });

    test('maps remaining permission and notSupported gates properly', () async {
      gateway.canStartResult = CanStartScan.noLocationPermissionRequired;
      expect(
        (await service.scan(
          deviceModel: 'Pixel 8',
          building: 'ENG',
          floor: '1',
          room: '101',
          spot: '',
        )).status,
        ScanOutcomeStatus.permissionError,
      );

      gateway.canStartResult = CanStartScan.noLocationPermissionUpgradeAccuracy;
      expect(
        (await service.scan(
          deviceModel: 'Pixel 8',
          building: 'ENG',
          floor: '1',
          room: '101',
          spot: '',
        )).status,
        ScanOutcomeStatus.permissionError,
      );

      gateway.canStartResult = CanStartScan.notSupported;
      expect(
        (await service.scan(
          deviceModel: 'Pixel 8',
          building: 'ENG',
          floor: '1',
          room: '101',
          spot: '',
        )).status,
        ScanOutcomeStatus.failed,
      );

      gateway.canStartResult = CanStartScan.yes;
      gateway.canGetResult = CanGetScannedResults.notSupported;
      expect(
        (await service.scan(
          deviceModel: 'Pixel 8',
          building: 'ENG',
          floor: '1',
          room: '101',
          spot: '',
        )).status,
        ScanOutcomeStatus.failed,
      );
    });

    test('handles platform exception from canStartScan gracefully', () async {
      gateway.throwOnCanStart = true;
      final outcome = await service.scan(
        deviceModel: 'Pixel 8',
        building: 'ENG',
        floor: '1',
        room: '101',
        spot: '',
      );
      expect(outcome.status, ScanOutcomeStatus.failed);
      expect(outcome.errorMessage, isNotEmpty);
      expect(gateway.hasActiveListener, isFalse);
    });

    test('cancelActiveScan aborts in-flight scan cleanly', () async {
      gateway.autoEmitAfterStart = false;

      final future = service.scan(
        deviceModel: 'Pixel 8',
        building: 'ENG',
        floor: '1',
        room: '101',
        spot: '',
      );

      await Future<void>.delayed(const Duration(milliseconds: 20));
      await service.cancelActiveScan();
      final outcome = await future;

      expect(outcome.status, ScanOutcomeStatus.cancelled);
      expect(gateway.hasActiveListener, isFalse);
    });

    test('preserves records with empty BSSID accurately', () async {
      gateway.nextResults = const <ScannedAccessPoint>[
        ScannedAccessPoint(
          ssid: 'OddAP',
          bssid: '',
          rssiDbm: -70,
          freqMhz: 2412,
        ),
      ];

      final outcome = await service.scan(
        deviceModel: 'Pixel 8',
        building: 'ENG',
        floor: '1',
        room: '101',
        spot: '',
      );

      expect(outcome.isSuccess, isTrue);
      expect(outcome.records.length, 1);
      expect(outcome.records.first.ssid, 'OddAP');
      expect(outcome.records.first.bssid, '');
    });

    test('rejects stale cached results matching pre-scan baseline until fresh scan arrives', () async {
      const stale = <ScannedAccessPoint>[
        ScannedAccessPoint(
          ssid: 'OldRoom',
          bssid: 'AA:00:00:00:00:01',
          rssiDbm: -55,
          freqMhz: 5180,
        ),
      ];
      const fresh = <ScannedAccessPoint>[
        ScannedAccessPoint(
          ssid: 'NewRoom',
          bssid: 'BB:00:00:00:00:02',
          rssiDbm: -49,
          freqMhz: 5180,
        ),
      ];

      final strictService = WifiScannerService(
        gateway: gateway,
        scanTimeout: const Duration(milliseconds: 200),
        burstSpacing: Duration.zero,
        rejectPreScanCache: true,
        now: () => now,
      );
      addTearDown(strictService.dispose);

      gateway.autoEmitAfterStart = false;
      // 1st read = pre-scan baseline (stale), 2nd read = stale replay, 3rd read = fresh.
      gateway.resultsQueue = <List<ScannedAccessPoint>>[stale, stale, fresh];

      final future = strictService.scan(
        deviceModel: 'Pixel 8',
        building: 'ENG',
        floor: '2',
        room: '205',
        spot: 'center',
      );

      await Future<void>.delayed(const Duration(milliseconds: 20));
      gateway.emitFreshResults(stale);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      gateway.emitFreshResults(fresh);

      final outcome = await future;
      expect(outcome.isSuccess, isTrue);
      expect(outcome.records.single.ssid, 'NewRoom');
      expect(outcome.records.single.bssid, 'BB:00:00:00:00:02');
    });

    test('waitForThrottle retries stale cache and completes full 3x burst', () async {
      const s1 = <ScannedAccessPoint>[
        ScannedAccessPoint(
          ssid: 'AP1',
          bssid: 'AA:00:00:00:00:01',
          rssiDbm: -50,
          freqMhz: 5180,
        ),
      ];
      const s2 = <ScannedAccessPoint>[
        ScannedAccessPoint(
          ssid: 'AP2',
          bssid: 'BB:00:00:00:00:02',
          rssiDbm: -55,
          freqMhz: 5200,
        ),
      ];
      const s3 = <ScannedAccessPoint>[
        ScannedAccessPoint(
          ssid: 'AP3',
          bssid: 'CC:00:00:00:00:03',
          rssiDbm: -60,
          freqMhz: 5220,
        ),
      ];

      final waitingService = WifiScannerService(
        gateway: gateway,
        scanTimeout: const Duration(milliseconds: 60),
        burstSpacing: Duration.zero,
        staleRetryDelay: const Duration(milliseconds: 10),
        cooldownTick: const Duration(milliseconds: 10),
        maxStaleRetries: 2,
        now: () => now,
        idGenerator: () {
          nextId++;
          return 'burst_$nextId';
        },
      );
      addTearDown(waitingService.dispose);

      gateway.autoEmitAfterStart = true;
      // Step 1 -> s1; step 2 -> s1 (stale -> times out -> retries) -> s2; step 3 -> s3.
      gateway.resultsQueue = <List<ScannedAccessPoint>>[s1, s1, s2, s3];

      final waits = <int>[];
      final outcome = await waitingService.scan(
        deviceModel: 'Pixel 8',
        building: 'ENG',
        floor: '2',
        room: '205',
        spot: 'center',
        burstCount: 3,
        waitForThrottle: true,
        onWaitingCooldown: (step, total, _) => waits.add(step),
      );

      expect(outcome.isSuccess, isTrue);
      expect(outcome.scanIds.length, 3);
      expect(outcome.records.map((r) => r.ssid).toList(), <String>[
        'AP1',
        'AP2',
        'AP3',
      ]);
      expect(waits, contains(2));
    });
  });
}
