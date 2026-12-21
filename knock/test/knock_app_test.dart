import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knock/core/core.dart';
import 'package:knock/features/home/home.dart';
import 'package:knock/features/settings/pause_sheet.dart';
import 'package:knock/features/splash/splash.dart';
import 'package:knock/professor_app.dart';
import 'package:material_ui/material_ui.dart';

class _FakeBatteryService implements BatteryService {
  bool allowed = false;
  int opened = 0;

  @override
  Future<bool> isIgnoringBatteryOptimizations() async => allowed;

  @override
  Future<bool> openBatterySettings() async {
    opened += 1;
    return true;
  }
}

void main() {
  group('Custom pause logic', () {
    test('future time today stays today', () {
      final now = DateTime(2026, 12, 20, 10, 0);
      final res = resolvePauseUntilTime(now: now, hour: 14, minute: 15);
      expect(res.isTomorrow, isFalse);
      expect(res.endTime, DateTime(2026, 12, 20, 14, 15));
      expect(res.duration, const Duration(hours: 4, minutes: 15));
    });

    test('past time today rolls to tomorrow', () {
      final now = DateTime(2026, 12, 20, 15, 0);
      final res = resolvePauseUntilTime(now: now, hour: 14, minute: 15);
      expect(res.isTomorrow, isTrue);
      expect(res.endTime, DateTime(2026, 12, 21, 14, 15));
    });

    test('clampCustomPauseDuration allows 1-minute precision from 1m to 12h', () {
      expect(clampCustomPauseDuration(0), const Duration(minutes: 1));
      expect(clampCustomPauseDuration(1), const Duration(minutes: 1));
      expect(clampCustomPauseDuration(17), const Duration(minutes: 17));
      expect(clampCustomPauseDuration(720), const Duration(hours: 12));
      expect(clampCustomPauseDuration(900), const Duration(hours: 12));
    });

    test('resume clears pause timestamp and restores sharing', () async {
      final now = DateTime(2026, 12, 20, 10, 0);
      final store = PreferencesStore.inMemory();
      final repo = LocalProfessorRepository(store: store, clock: () => now);

      await repo.pauseSharing(const Duration(minutes: 30));
      expect(store.pausedUntil, DateTime(2026, 12, 20, 10, 30));

      final resumed = await repo.resumeSharing();
      expect(resumed.pausedUntil, isNull);
      expect(resumed.isSharing, isTrue);
      expect(store.pausedUntil, isNull);
    });
  });

  group('Availability colors', () {
    test('maps exact semantic colors per availability', () {
      expect(
        availabilityChipColors(Availability.free),
        (bg: KnockAccents.freeGreen, fg: BwColors.black),
      );
      expect(
        availabilityChipColors(Availability.busy),
        (bg: KnockAccents.busyOrange, fg: BwColors.black),
      );
      expect(
        availabilityChipColors(Availability.offDuty),
        (bg: KnockAccents.offDutyRed, fg: BwColors.white),
      );
      expect(
        availabilityChipColors(Availability.inClass),
        (bg: BwColors.white, fg: BwColors.black),
      );
    });
  });

  group('Persistence: auto-off & three themes', () {
    test('auto-off accepts any arbitrary hour and minute', () async {
      final store = PreferencesStore.inMemory();
      await store.setAutoOffTime(21, 47);
      expect(store.autoOffHour, 21);
      expect(store.autoOffMinute, 47);
    });

    test('three theme modes persist in PreferencesStore', () async {
      final store = PreferencesStore.inMemory();
      expect(store.themeMode, AppThemeMode.oledDark);

      await store.setThemeMode(AppThemeMode.morning);
      expect(store.themeMode, AppThemeMode.morning);

      await store.setThemeMode(AppThemeMode.system);
      expect(store.themeMode, AppThemeMode.system);
    });
  });

  group('Layout: nav never overlaps last scrollable item', () {
    for (final mode in [AppThemeMode.oledDark, AppThemeMode.morning]) {
      testWidgets('Home clears floating nav in ${mode.label}', (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = PreferencesStore.inMemory();
        await store.setProfile(
          title: '',
          fullName: 'Test Faculty',
          department: 'Design',
          email: 'test@woxsen.edu.in',
        );
        await store.setOnboardingDone(true);
        await store.setThemeMode(mode);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              preferencesStoreProvider.overrideWithValue(store),
              batteryServiceProvider.overrideWithValue(_FakeBatteryService()),
            ],
            child: const ProfessorApp(skipSplash: true),
          ),
        );
        await tester.pumpAndSettle();

        final scrollable = find.byType(SingleChildScrollView).first;
        await tester.drag(scrollable, const Offset(0, -1000));
        await tester.pumpAndSettle();

        final noteRect = tester.getRect(find.byType(TextField).first);
        final navTop = 800 - BwSpace.navMargin - BwSpace.navHeight;
        expect(noteRect.bottom, lessThanOrEqualTo(navTop));
      });
    }
  });

  group('SplashDoor opening animation', () {
    const overlayKey = Key('knock_splash_overlay');

    testWidgets('shows on cold start even with a saved profile', (tester) async {
      final store = PreferencesStore.inMemory();
      await store.setProfile(
        title: 'Dr.',
        fullName: 'Test Faculty',
        department: 'Design',
        email: 'test@woxsen.edu.in',
      );
      await store.setOnboardingDone(true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesStoreProvider.overrideWithValue(store),
            batteryServiceProvider.overrideWithValue(_FakeBatteryService()),
          ],
          child: const ProfessorApp(),
        ),
      );
      await tester.pump();
      expect(find.byType(SplashDoor), findsOneWidget);
      expect(find.byKey(overlayKey), findsOneWidget);

      // Drain the animation cleanly before ending the test.
      await tester.pump(const Duration(milliseconds: 2900));
      await tester.pumpAndSettle();
      expect(find.byKey(overlayKey), findsNothing);
    });

    testWidgets('completes, removes overlay, and makes destination interactive',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: SplashDoor(
            destination: Scaffold(body: Center(child: Text('Ready'))),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(overlayKey), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 2900));
      await tester.pumpAndSettle();
      expect(find.text('Ready'), findsOneWidget);
      expect(find.byKey(overlayKey), findsNothing);
    });

    testWidgets('tapping skips immediately with short fade', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: SplashDoor(
            destination: Scaffold(body: Center(child: Text('Skipped'))),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(overlayKey));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('Skipped'), findsOneWidget);
      expect(find.byKey(overlayKey), findsNothing);
    });

    testWidgets('reduce motion shows static version then fades to destination',
        (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: SplashDoor(
              destination: Scaffold(body: Center(child: Text('Reduced'))),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(overlayKey), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();
      expect(find.text('Reduced'), findsOneWidget);
      expect(find.byKey(overlayKey), findsNothing);
    });
  });

  group('Email validation', () {
    test('accepts standard emails including Gmail and Woxsen', () {
      expect(isValidEmail('faculty@woxsen.edu.in'), isTrue);
      expect(isValidEmail('professor.name@gmail.com'), isTrue);
      expect(isValidEmail('  User+tag@Sub.Domain.Org  '), isTrue);
      expect(isValidWoxsenEmail('professor@gmail.com'), isTrue);
    });

    test('rejects invalid email formats', () {
      expect(isValidEmail(''), isFalse);
      expect(isValidEmail('not-an-email'), isFalse);
      expect(isValidEmail('missing@tld'), isFalse);
      expect(isValidEmail('has space@gmail.com'), isFalse);
      expect(isValidEmail('@gmail.com'), isFalse);
    });

    test('hasProfile accepts Gmail addresses', () async {
      final store = PreferencesStore.inMemory();
      await store.setProfile(
        title: 'Dr.',
        fullName: 'Farhan Ansari',
        department: 'CSE',
        email: 'farhan@gmail.com',
      );
      expect(store.hasProfile, isTrue);
      expect(AppPrefsState.fromStore(store).hasProfile, isTrue);
    });

    test('splitProfessorDisplayName preserves Dr./Prof. titles cleanly', () {
      expect(
        splitProfessorDisplayName('Dr. Farhan Ansari'),
        (title: 'Dr.', fullName: 'Farhan Ansari'),
      );
      expect(
        splitProfessorDisplayName('Prof. Rao'),
        (title: 'Prof.', fullName: 'Rao'),
      );
      expect(
        splitProfessorDisplayName('Ananya Rao'),
        (title: '', fullName: 'Ananya Rao'),
      );
    });
  });
}
