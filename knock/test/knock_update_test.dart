import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:knock/core/core.dart';

void main() {
  group('UpdateLogic version comparison', () {
    test('compares numerically so 0.0.10 > 0.0.9', () {
      expect(UpdateLogic.compareVersions('0.0.10', '0.0.9'), greaterThan(0));
      expect(UpdateLogic.compareVersions('v0.0.10', '0.0.9'), greaterThan(0));
      expect(
        UpdateLogic.compareVersions('knock-v0.1.0', 'knock-v0.0.9'),
        greaterThan(0),
      );
      expect(UpdateLogic.compareVersions('0.0.2', '0.0.2'), 0);
      expect(UpdateLogic.compareVersions('0.0.1', '0.0.2'), lessThan(0));
    });
  });

  group('UpdateLogic release filtering', () {
    final sampleReleases = jsonEncode([
      {
        'tag_name': 'knockit-v9.9.9',
        'draft': false,
        'prerelease': false,
        'assets': [
          {
            'name': 'knockit-9.9.9.apk',
            'size': 1000,
            'browser_download_url':
                'https://github.com/Rish3666/ap-loc/releases/download/knockit-v9.9.9/knockit-9.9.9.apk',
          }
        ],
      },
      {
        'tag_name': 'knock-v0.0.5',
        'draft': true,
        'prerelease': false,
        'assets': [
          {
            'name': 'knock-0.0.5.apk',
            'size': 1000,
            'browser_download_url':
                'https://github.com/Rish3666/ap-loc/releases/download/knock-v0.0.5/knock-0.0.5.apk',
          }
        ],
      },
      {
        'tag_name': 'knock-v0.0.4',
        'draft': false,
        'prerelease': false,
        'assets': [],
      },
      {
        'tag_name': 'knock-v0.0.3',
        'draft': false,
        'prerelease': true,
        'body': '# Changes\n- Fixed **bug**',
        'assets': [
          {
            'name': 'knock-0.0.3.apk',
            'size': 2048,
            'browser_download_url':
                'https://github.com/Rish3666/ap-loc/releases/download/knock-v0.0.3/knock-0.0.3.apk',
          }
        ],
      },
    ]);

    test('filters wrong prefix, drafts, missing assets, and respects prerelease flag', () {
      final found = UpdateLogic.pickNewestUpdate(
        sampleReleases,
        currentVersion: '0.0.2',
        includePreReleases: true,
      );
      expect(found, isNotNull);
      expect(found!.tagName, 'knock-v0.0.3');
      expect(found.isPreRelease, isTrue);
      expect(found.notes, isNot(contains('**')));

      final stableOnly = UpdateLogic.pickNewestUpdate(
        sampleReleases,
        currentVersion: '0.0.2',
        includePreReleases: false,
      );
      expect(stableOnly, isNull);
    });

    test('accepts PinHere and legacy locopin APK asset names', () {
      for (final assetName in <String>[
        'PinHere-v0.0.6.apk',
        'locopin(prof.)-0.0.6.apk',
        'locopin.prof.-0.0.6.apk',
        'locopin-0.0.6.apk',
      ]) {
        final payload = jsonEncode([
          {
            'tag_name': 'knock-v0.0.6',
            'draft': false,
            'prerelease': true,
            'assets': [
              {
                'name': assetName,
                'size': 4096,
                'browser_download_url':
                    'https://github.com/Rish3666/ap-loc/releases/download/knock-v0.0.6/$assetName',
              }
            ],
          },
        ]);
        final match = UpdateLogic.pickNewestUpdate(
          payload,
          currentVersion: '0.0.5',
        );
        expect(match, isNotNull, reason: 'Expected $assetName to match');
        expect(match!.apkName, assetName);
      }
    });
  });

  group('Snooze & 12-hour auto-check throttle', () {
    test('snooze suppresses matching version until expiry', () {
      final now = DateTime(2026, 12, 20, 12, 0);
      expect(
        UpdateLogic.isSnoozed(
          version: '0.0.3',
          snoozedVersion: '0.0.3',
          snoozedUntil: now.add(const Duration(hours: 2)),
          now: now,
        ),
        isTrue,
      );
      expect(
        UpdateLogic.isSnoozed(
          version: '0.0.3',
          snoozedVersion: '0.0.3',
          snoozedUntil: now.subtract(const Duration(minutes: 1)),
          now: now,
        ),
        isFalse,
      );
    });

    test('auto-check throttles to once every 12 hours', () {
      final now = DateTime(2026, 12, 20, 12, 0);
      expect(UpdateLogic.shouldAutoCheck(lastCheck: null, now: now), isTrue);
      expect(
        UpdateLogic.shouldAutoCheck(
          lastCheck: now.subtract(const Duration(hours: 11)),
          now: now,
        ),
        isFalse,
      );
      expect(
        UpdateLogic.shouldAutoCheck(
          lastCheck: now.subtract(const Duration(hours: 12)),
          now: now,
        ),
        isTrue,
      );
    });
  });

  group('KnockUpdateService with fake HTTP client', () {
    test('handles 403 rate limit cleanly', () async {
      final svc = KnockUpdateService(
        fetcher: (_, {etag}) async =>
            const UpdateHttpResponse(statusCode: 403, body: ''),
      );
      final out = await svc.checkForUpdates(currentVersion: '0.0.2');
      expect(out.result.status, UpdateCheckStatus.error);
      expect(out.result.message, contains('rate limit'));
    });
  });

  group('LocationDebouncer', () {
    test('requires 2 consecutive matching rooms then respects 5m heartbeat', () {
      final debouncer = LocationDebouncer();
      const r1 = LocatedRoom(
        building: 'Law-block',
        floor: '1',
        room: 'E-104',
        confidence: 0.9,
      );
      const r2 = LocatedRoom(
        building: 'Law-block',
        floor: '1',
        room: 'E-105',
        confidence: 0.9,
      );
      final t0 = DateTime(2026, 12, 20, 10, 0);

      expect(debouncer.ingest(r1, t0), isNull);
      expect(debouncer.ingest(r1, t0.add(const Duration(seconds: 50))), equals(r1));
      // Same room within 5 min -> suppressed.
      expect(debouncer.ingest(r1, t0.add(const Duration(minutes: 2))), isNull);
      // Same room at 5+ min -> heartbeat emitted.
      expect(debouncer.ingest(r1, t0.add(const Duration(minutes: 6))), equals(r1));
      // Different room once -> pending only.
      expect(debouncer.ingest(r2, t0.add(const Duration(minutes: 7))), isNull);
      // Different room twice -> confirmed immediately.
      expect(debouncer.ingest(r2, t0.add(const Duration(minutes: 8))), equals(r2));
    });
  });
}
