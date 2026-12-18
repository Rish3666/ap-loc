import 'package:campus_mapper/models/wifi_scan_record.dart';
import 'package:campus_mapper/services/location_guard_service.dart';
import 'package:campus_mapper/theme/app_theme.dart';
import 'package:campus_mapper/widgets/ap_list_tile.dart';
import 'package:campus_mapper/widgets/permission_banner.dart';
import 'package:campus_mapper/widgets/scan_controls_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap({
  required Widget child,
  double width = 360,
  double textScale = 1.0,
}) {
  return MaterialApp(
    themeMode: ThemeMode.dark,
    theme: AppTheme.dark,
    darkTheme: AppTheme.dark,
    home: MediaQuery(
      data: MediaQueryData(
        size: Size(width, 800),
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(
        body: SizedBox(width: width, child: child),
      ),
    ),
  );
}

WifiScanRecord _ap({
  String ssid = 'CampusWiFi',
  String bssid = 'A4:2B:8C:11:22:33',
  int rssiDbm = -54,
  int freqMhz = 5180,
}) {
  return WifiScanRecord(
    scanId: 's_1',
    timestampMs: 1700000000000,
    deviceModel: 'Pixel 8',
    building: 'ENG',
    floor: '2',
    room: '204',
    spot: 'center',
    ssid: ssid,
    bssid: bssid,
    rssiDbm: rssiDbm,
    freqMhz: freqMhz,
  );
}

void main() {
  group('PermissionBanner', () {
    testWidgets('hides when ready', (tester) async {
      await tester.pumpWidget(
        _wrap(
          child: PermissionBanner(
            status: LocationGuardStatus.ready,
            onAction: () {},
          ),
        ),
      );

      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('renders missing, blocked, approximate, and location-off states', (
      tester,
    ) async {
      final cases = <(LocationGuardStatus, String, String)>[
        (
          LocationGuardStatus.permissionDenied,
          'Location access needed',
          'Allow',
        ),
        (
          LocationGuardStatus.permissionPermanentlyDenied,
          'Location access blocked',
          'Settings',
        ),
        (
          LocationGuardStatus.approximateOnly,
          'Location access needed',
          'Settings',
        ),
        (LocationGuardStatus.locationServiceOff, 'Location is off', 'Turn on'),
      ];

      for (final (status, message, actionLabel) in cases) {
        var tapped = false;
        await tester.pumpWidget(
          _wrap(
            child: PermissionBanner(
              status: status,
              onAction: () => tapped = true,
            ),
          ),
        );

        expect(find.text(message), findsOneWidget);
        expect(find.widgetWithText(FilledButton, actionLabel), findsOneWidget);

        await tester.tap(find.widgetWithText(FilledButton, actionLabel));
        expect(tapped, isTrue);
      }
    });

    testWidgets('does not overflow at 360dp width and 200% font scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrap(
          width: 360,
          textScale: 2.0,
          child: PermissionBanner(
            status: LocationGuardStatus.permissionPermanentlyDenied,
            onAction: () {},
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Location access blocked'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
    });
  });

  group('ApListTile and ListView.builder', () {
    testWidgets('renders hidden SSID as (hidden) and full band labels', (
      tester,
    ) async {
      final records = <WifiScanRecord>[
        _ap(ssid: '', freqMhz: 2437, rssiDbm: -78),
        _ap(ssid: 'FiveG', freqMhz: 5180, rssiDbm: -52),
        _ap(ssid: 'SixG', freqMhz: 6155, rssiDbm: -66),
      ];

      await tester.pumpWidget(
        _wrap(
          child: ListView.builder(
            itemCount: records.length,
            itemBuilder: (context, index) => ApListTile(record: records[index]),
          ),
        ),
      );

      expect(find.text('(hidden)'), findsOneWidget);
      expect(find.text('2.4 GHz'), findsOneWidget);
      expect(find.text('5 GHz'), findsOneWidget);
      expect(find.text('6 GHz'), findsOneWidget);
      expect(find.text('-78 dBm'), findsOneWidget);
      expect(find.text('-52 dBm'), findsOneWidget);
      expect(find.text('-66 dBm'), findsOneWidget);
    });

    testWidgets('ellipsizes 40-char SSID and avoids overflow at 360dp / 200% scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const longSsid = 'CampusEngineeringWirelessNetworkLongName';
      expect(longSsid.length, 40);

      await tester.pumpWidget(
        _wrap(
          width: 360,
          textScale: 2.0,
          child: ApListTile(record: _ap(ssid: longSsid, rssiDbm: -61)),
        ),
      );

      expect(tester.takeException(), isNull);
      final textWidget = tester.widget<Text>(find.text(longSsid));
      expect(textWidget.overflow, TextOverflow.ellipsis);
      expect(textWidget.maxLines, 1);
    });

    testWidgets('virtualizes 100+ AP rows via ListView.builder', (
      tester,
    ) async {
      final records = List<WifiScanRecord>.generate(
        120,
        (i) => _ap(
          ssid: 'AP_$i',
          bssid: 'AA:BB:CC:00:${(i ~/ 256).toRadixString(16).padLeft(2, '0')}:${(i % 256).toRadixString(16).padLeft(2, '0')}',
          rssiDbm: -40 - (i % 55),
          freqMhz: i.isEven ? 5180 : 2412,
        ),
      );

      await tester.pumpWidget(
        _wrap(
          child: ListView.builder(
            itemExtent: AppSpacing.listItemExtent,
            itemCount: records.length,
            itemBuilder: (context, index) => ApListTile(record: records[index]),
          ),
        ),
      );

      expect(find.byType(ListView), findsOneWidget);
      expect(find.text('AP_0'), findsOneWidget);
      // Virtualized: bottom items are not built until scrolled into view.
      expect(find.text('AP_119'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('AP_119'),
        500,
        scrollable: find.byType(Scrollable),
      );
      expect(find.text('AP_119'), findsOneWidget);
    });
  });

  group('ScanControlsBar', () {
    testWidgets('handles enabled, disabled, scanning, burst, and cooldown states', (
      tester,
    ) async {
      final state = ValueNotifier<ScanButtonState>(ScanButtonState.idle);
      addTearDown(state.dispose);

      var selectedBurst = 1;
      var scanTaps = 0;

      await tester.pumpWidget(
        _wrap(
          child: ScanControlsBar(
            scanStateListenable: state,
            burstCount: selectedBurst,
            onBurstChanged: (value) => selectedBurst = value,
            onScan: () => scanTaps++,
          ),
        ),
      );

      final scanFinder = find.widgetWithText(FilledButton, 'Scan');
      expect(scanFinder, findsOneWidget);
      expect(tester.getSize(scanFinder).height, greaterThanOrEqualTo(56));

      await tester.tap(scanFinder);
      expect(scanTaps, 1);

      await tester.tap(find.text('3x'));
      expect(selectedBurst, 3);

      // Scanning disables button and shows Scanning…
      state.value = const ScanButtonState(
        isScanning: true,
        burstStep: 0,
        burstTotal: 1,
        cooldownSeconds: 0,
      );
      await tester.pump();
      expect(find.text('Scanning…'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);

      // Burst progress label
      state.value = const ScanButtonState(
        isScanning: true,
        burstStep: 2,
        burstTotal: 3,
        cooldownSeconds: 0,
      );
      await tester.pump();
      expect(find.text('Scan 2 of 3…'), findsOneWidget);

      // Cooldown disables button and ticks down
      state.value = const ScanButtonState(
        isScanning: false,
        burstStep: 0,
        burstTotal: 1,
        cooldownSeconds: 42,
      );
      await tester.pump();
      expect(find.text('Wait 42s'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);

      // Re-enables at 0s
      state.value = ScanButtonState.idle;
      await tester.pump();
      expect(find.widgetWithText(FilledButton, 'Scan'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
    });

    testWidgets('disables Scan when enabled is false and avoids overflow at 360dp / 200% scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final state = ValueNotifier<ScanButtonState>(ScanButtonState.idle);
      addTearDown(state.dispose);

      await tester.pumpWidget(
        _wrap(
          width: 360,
          textScale: 2.0,
          child: ScanControlsBar(
            scanStateListenable: state,
            burstCount: 1,
            enabled: false,
            onBurstChanged: (_) {},
            onScan: () {},
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    });
  });
}
