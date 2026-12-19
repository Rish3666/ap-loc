import 'dart:async';
import 'dart:io';

import 'package:campus_mapper/main.dart';
import 'package:campus_mapper/models/wifi_scan_record.dart';
import 'package:campus_mapper/services/csv_storage_service.dart';
import 'package:campus_mapper/services/device_service.dart';
import 'package:campus_mapper/services/location_guard_service.dart';
import 'package:campus_mapper/services/preferences_service.dart';
import 'package:campus_mapper/services/wifi_scanner_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wifi_scan/wifi_scan.dart';

class _FakeLocationGuardBackend implements LocationGuardBackend {
  _FakeLocationGuardBackend({
    this.locationStatus = ph.PermissionStatus.granted,
    this.serviceEnabled = true,
  });

  ph.PermissionStatus locationStatus;
  final ph.PermissionStatus nearbyStatus = ph.PermissionStatus.granted;
  final LocationAccuracyStatus accuracy = LocationAccuracyStatus.precise;
  bool serviceEnabled;

  @override
  Future<ph.PermissionStatus> locationPermissionStatus() async =>
      locationStatus;

  @override
  Future<ph.PermissionStatus> requestLocationPermission() async =>
      locationStatus;

  @override
  Future<bool> requiresNearbyWifiPermission() async => true;

  @override
  Future<ph.PermissionStatus> nearbyWifiPermissionStatus() async => nearbyStatus;

  @override
  Future<ph.PermissionStatus> requestNearbyWifiPermission() async =>
      nearbyStatus;

  @override
  Future<LocationAccuracyStatus> locationAccuracy() async => accuracy;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Future<bool> openAppSettings() async => true;
}

class _FakeWifiScanGateway implements WifiScanGateway {
  final StreamController<List<ScannedAccessPoint>> _controller =
      StreamController<List<ScannedAccessPoint>>.broadcast();

  CanStartScan canStartResult = CanStartScan.yes;
  CanGetScannedResults canGetResult = CanGetScannedResults.yes;
  bool autoEmitAfterStart = true;
  List<ScannedAccessPoint> nextResults = const <ScannedAccessPoint>[];

  @override
  Future<CanStartScan> canStartScan({bool askPermissions = false}) async =>
      canStartResult;

  @override
  Future<CanGetScannedResults> canGetScannedResults({
    bool askPermissions = false,
  }) async => canGetResult;

  @override
  Stream<List<ScannedAccessPoint>> get onScannedResultsAvailable =>
      _controller.stream;

  @override
  Future<bool> startScan() async {
    if (autoEmitAfterStart) {
      scheduleMicrotask(() {
        if (!_controller.isClosed) {
          _controller.add(nextResults);
        }
      });
    }
    return true;
  }

  @override
  Future<List<ScannedAccessPoint>> getScannedResults() async => nextResults;

  Future<void> close() => _controller.close();
}

WifiScanRecord _record({
  required String scanId,
  required String bssid,
  required int rssiDbm,
  int freqMhz = 5180,
  String ssid = 'CampusWiFi',
}) {
  return WifiScanRecord(
    scanId: scanId,
    timestampMs: 1700000000000,
    deviceModel: 'Pixel Test',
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

class _InMemoryCsvStorageService extends CsvStorageService {
  _InMemoryCsvStorageService([List<WifiScanRecord>? seed])
    : _records = List<WifiScanRecord>.from(seed ?? const <WifiScanRecord>[]);

  final List<WifiScanRecord> _records;

  @override
  Future<int> appendScan(List<WifiScanRecord> records) async {
    _records.addAll(records);
    return records.length;
  }

  @override
  Future<LatestScanSnapshot> loadLatestScan() async {
    if (_records.isEmpty) return LatestScanSnapshot.empty;
    final lastScanId = _records.last.scanId;
    final latest = WifiScanRecord.sortByRssiDesc(
      _records.where((r) => r.scanId == lastScanId).toList(),
    );
    final scanIds = _records.map((r) => r.scanId).toSet();
    return LatestScanSnapshot(
      records: List<WifiScanRecord>.unmodifiable(latest),
      lastScanId: lastScanId,
      totalScans: scanIds.length,
      totalRows: _records.length,
    );
  }

  @override
  Future<UndoResult> undoLastScan() async {
    if (_records.isEmpty) return UndoResult.empty;
    final targetScanId = _records.last.scanId;
    final before = _records.length;
    _records.removeWhere((r) => r.scanId == targetScanId);
    final removedCount = before - _records.length;
    final next = await loadLatestScan();
    return UndoResult(
      removedCount: removedCount,
      removedScanId: targetScanId,
      previousScanRecords: next.records,
      totalScans: next.totalScans,
      totalRows: next.totalRows,
    );
  }

  @override
  Future<List<WifiScanRecord>> loadRecordsForScanIds(Set<String> scanIds) async =>
      _records.where((r) => scanIds.contains(r.scanId)).toList(growable: false);

  @override
  Future<File?> exportFile() async => null;
}

void main() {
  late _FakeWifiScanGateway gateway;
  late _InMemoryCsvStorageService storage;
  late PreferencesService preferences;
  late WifiScannerService scanner;
  late DeviceService deviceService;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    preferences = PreferencesService(prefs);
    storage = _InMemoryCsvStorageService();
    gateway = _FakeWifiScanGateway();
    scanner = WifiScannerService(
      gateway: gateway,
      scanTimeout: const Duration(milliseconds: 120),
      burstSpacing: Duration.zero,
    );
    deviceService = DeviceService(overrideModel: 'Pixel Test');
  });

  tearDown(() async {
    await scanner.dispose();
    await gateway.close();
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    required _FakeLocationGuardBackend guardBackend,
    double width = 412,
    double height = 915,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: Size(width, height),
          textScaler: TextScaler.linear(textScale),
        ),
        child: CampusMapperApp(
          preferences: preferences,
          storage: storage,
          locationGuard: LocationGuardService(backend: guardBackend),
          scanner: scanner,
          deviceService: deviceService,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('forces ThemeMode.dark (no light theme) and renders >=48dp Scan CTA', (
    tester,
  ) async {
    await pumpApp(tester, guardBackend: _FakeLocationGuardBackend());

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.themeMode, ThemeMode.dark);
    expect(materialApp.theme?.brightness, Brightness.dark);
    expect(materialApp.darkTheme?.brightness, Brightness.dark);

    final scanButton = find.widgetWithText(FilledButton, 'Scan');
    expect(scanButton, findsOneWidget);

    final ctx = tester.element(scanButton);
    expect(Theme.of(ctx).brightness, Brightness.dark);
    expect(tester.getSize(scanButton).height, greaterThanOrEqualTo(48));

    // Empty state + disabled Undo/Export
    expect(find.text('No scans yet'), findsOneWidget);
    expect(find.text('Enter location labels and tap Scan.'), findsOneWidget);
    expect(
      tester.widget<TextButton>(find.widgetWithText(TextButton, 'Undo')).onPressed,
      isNull,
    );
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Export'))
          .onPressed,
      isNull,
    );
    expect(find.text('Location is off'), findsNothing);
  });

  testWidgets('switches between Map and Live tabs while preserving Map state', (
    tester,
  ) async {
    await pumpApp(tester, guardBackend: _FakeLocationGuardBackend());

    await tester.enterText(find.widgetWithText(TextField, 'Building'), 'ENG');
    await tester.enterText(find.widgetWithText(TextField, 'Floor'), '2');
    await tester.enterText(find.widgetWithText(TextField, 'Room'), '204');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Live'));
    await tester.pumpAndSettle();

    expect(find.text('Live tracking'), findsOneWidget);
    expect(find.text('Tap Locate to find your room.'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Locate'), findsOneWidget);

    await tester.tap(find.text('Map'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'Scan'), findsOneWidget);
    expect(find.text('ENG'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('204'), findsOneWidget);
    expect(preferences.building, 'ENG');
    expect(preferences.floor, '2');
  });

  testWidgets('shows PermissionBanner and disables Scan when location is off', (
    tester,
  ) async {
    await pumpApp(
      tester,
      guardBackend: _FakeLocationGuardBackend(serviceEnabled: false),
    );

    expect(find.text('Location is off'), findsOneWidget);
    expect(find.text('Turn on'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Scan'))
          .onPressed,
      isNull,
    );
  });

  testWidgets('shows PermissionBanner and disables Scan when permission denied', (
    tester,
  ) async {
    await pumpApp(
      tester,
      guardBackend: _FakeLocationGuardBackend(
        locationStatus: ph.PermissionStatus.denied,
      ),
    );

    expect(find.text('Location access needed'), findsOneWidget);
    expect(find.text('Allow'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Scan'))
          .onPressed,
      isNull,
    );
  });

  testWidgets('shows PermissionBanner and disables Scan when permission blocked', (
    tester,
  ) async {
    await pumpApp(
      tester,
      guardBackend: _FakeLocationGuardBackend(
        locationStatus: ph.PermissionStatus.permanentlyDenied,
      ),
    );

    expect(find.text('Location access blocked'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Scan'))
          .onPressed,
      isNull,
    );
  });

  testWidgets('validates required fields inline before scanning', (tester) async {
    await pumpApp(tester, guardBackend: _FakeLocationGuardBackend());

    await tester.tap(find.widgetWithText(FilledButton, 'Scan'));
    await tester.pumpAndSettle();

    expect(find.text('Required'), findsWidgets);
  });

  testWidgets('displays cooldown countdown and throttling tip when CanStartScan.failed', (
    tester,
  ) async {
    gateway.canStartResult = CanStartScan.failed;
    await pumpApp(tester, guardBackend: _FakeLocationGuardBackend());

    await tester.enterText(find.widgetWithText(TextField, 'Building'), 'ENG');
    await tester.enterText(find.widgetWithText(TextField, 'Floor'), '2');
    await tester.enterText(find.widgetWithText(TextField, 'Room'), '204');
    await tester.tap(find.widgetWithText(FilledButton, 'Scan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.textContaining('Wait '), findsWidgets);
    expect(
      find.textContaining('Developer Options -> Wi-Fi scan throttling'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(find.byType(FilledButton).last)
          .onPressed,
      isNull,
    );
  });

  testWidgets('loads 100+ APs via ListView.builder, renders hidden/ellipsis, and Undo removes last scan', (
    tester,
  ) async {
    final manyAps = List<WifiScanRecord>.generate(
      110,
      (i) => _record(
        scanId: 'scan_1',
        ssid: i == 0
            ? 'CampusEngineeringWirelessNetworkLongName'
            : (i == 1 ? '' : 'AP_$i'),
        bssid:
            'A4:2B:8C:00:${(i ~/ 256).toRadixString(16).padLeft(2, '0')}:${(i % 256).toRadixString(16).padLeft(2, '0')}',
        rssiDbm: -45 - (i % 45),
        freqMhz: i == 0 ? 5180 : 2412,
      ),
    );
    await storage.appendScan(manyAps);

    await pumpApp(
      tester,
      guardBackend: _FakeLocationGuardBackend(),
      width: 412,
      height: 915,
    );

    expect(find.byType(ListView), findsOneWidget);
    expect(find.text('110 saved · 5 GHz A4:2B:8C · -45 dBm'), findsOneWidget);
    expect(find.text('(hidden)'), findsOneWidget);
    final longText = tester.widget<Text>(
      find.text('CampusEngineeringWirelessNetworkLongName'),
    );
    expect(longText.overflow, TextOverflow.ellipsis);

    // Undo removes all 110 rows of scan_1 and restores empty state.
    await tester.tap(find.widgetWithText(TextButton, 'Undo'));
    await tester.pumpAndSettle();

    expect(find.text('Removed last scan'), findsOneWidget);
    expect(find.text('No scans yet'), findsOneWidget);
  });

  testWidgets('has zero RenderFlex overflow at 360dp width and 200% font scale', (
    tester,
  ) async {
    await storage.appendScan(<WifiScanRecord>[
      _record(
        scanId: 'scan_big',
        ssid: 'CampusEngineeringWirelessNetworkLongName',
        bssid: 'A4:2B:8C:11:22:33',
        rssiDbm: -54,
        freqMhz: 5180,
      ),
      _record(
        scanId: 'scan_big',
        ssid: '',
        bssid: '0C:8E:29:44:10:02',
        rssiDbm: -81,
        freqMhz: 2412,
      ),
    ]);

    await pumpApp(
      tester,
      guardBackend: _FakeLocationGuardBackend(serviceEnabled: false),
      width: 360,
      height: 800,
      textScale: 2.0,
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Location is off'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Scan'), findsOneWidget);
  });
}
