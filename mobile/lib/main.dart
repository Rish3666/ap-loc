import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/live_track_screen.dart';
import 'screens/mapper_screen.dart';
import 'services/csv_storage_service.dart';
import 'services/device_service.dart';
import 'services/location_guard_service.dart';
import 'services/preferences_service.dart';
import 'services/supabase_service.dart';
import 'services/wifi_scanner_service.dart';
import 'theme/app_theme.dart';

const SystemUiOverlayStyle _darkOverlayStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.light,
  systemNavigationBarContrastEnforced: false,
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(_darkOverlayStyle);

  PreferencesService? preferences;
  CsvStorageService? storage;
  try {
    preferences = await PreferencesService.open();
  } catch (_) {
    // Screen falls back to in-memory startup if preferences cannot load.
  }
  try {
    storage = await CsvStorageService.open();
  } catch (_) {
    // Screen retries initialization lazily if storage cannot open early.
  }

  final sharedThrottle = ThrottleTracker();
  final supabaseService = SupabaseService();

  runApp(
    CampusMapperApp(
      preferences: preferences,
      storage: storage,
      supabaseService: supabaseService,
      liveScanner: WifiScannerService(
        throttleTracker: sharedThrottle,
        rejectPreScanCache: true,
      ),
      mapScanner: WifiScannerService(
        throttleTracker: sharedThrottle,
        rejectPreScanCache: true,
      ),
      ownsServices: true,
    ),
  );
}

/// Root widget for Campus Mapper. Strictly dark mode only with zero theme toggle.
class CampusMapperApp extends StatelessWidget {
  const CampusMapperApp({
    super.key,
    this.preferences,
    this.storage,
    this.locationGuard,
    this.scanner,
    this.mapScanner,
    this.liveScanner,
    this.deviceService,
    this.supabaseService,
    this.ownsServices = false,
  });

  final PreferencesService? preferences;
  final CsvStorageService? storage;
  final LocationGuardService? locationGuard;
  final WifiScannerService? scanner;
  final WifiScannerService? mapScanner;
  final WifiScannerService? liveScanner;
  final DeviceService? deviceService;
  final SupabaseService? supabaseService;
  final bool ownsServices;

  @override
  Widget build(BuildContext context) {
    final darkTheme = AppTheme.dark;
    return MaterialApp(
      title: 'Campus Mapper',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      theme: darkTheme,
      darkTheme: darkTheme,
      home: AnnotatedRegion<SystemUiOverlayStyle>(
        value: _darkOverlayStyle,
        child: _AppShell(
          preferences: preferences,
          storage: storage,
          locationGuard: locationGuard,
          mapScanner: mapScanner ?? scanner,
          liveScanner: liveScanner ?? scanner,
          deviceService: deviceService,
          supabaseService: supabaseService,
          ownsServices: ownsServices,
        ),
      ),
    );
  }
}

class _AppShell extends StatefulWidget {
  const _AppShell({
    this.preferences,
    this.storage,
    this.locationGuard,
    this.mapScanner,
    this.liveScanner,
    this.deviceService,
    this.supabaseService,
    this.ownsServices = false,
  });

  final PreferencesService? preferences;
  final CsvStorageService? storage;
  final LocationGuardService? locationGuard;
  final WifiScannerService? mapScanner;
  final WifiScannerService? liveScanner;
  final DeviceService? deviceService;
  final SupabaseService? supabaseService;
  final bool ownsServices;

  @override
  State<_AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<_AppShell> {
  int _selectedIndex = 0;

  @override
  void dispose() {
    if (widget.ownsServices) {
      widget.supabaseService?.dispose();
      final mapScanner = widget.mapScanner;
      if (mapScanner != null) {
        unawaited(mapScanner.dispose());
      }
      final liveScanner = widget.liveScanner;
      if (liveScanner != null && !identical(liveScanner, mapScanner)) {
        unawaited(liveScanner.dispose());
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      resizeToAvoidBottomInset: false,
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          MapperScreen(
            preferences: widget.preferences,
            storage: widget.storage,
            locationGuard: widget.locationGuard,
            scanner: widget.mapScanner,
            deviceService: widget.deviceService,
            supabaseService: widget.supabaseService,
          ),
          LiveTrackScreen(
            locationGuard: widget.locationGuard,
            scanner: widget.liveScanner,
            deviceService: widget.deviceService,
            supabaseService: widget.supabaseService,
          ),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(
            top: BorderSide(color: AppColors.borderHairline, width: 1),
          ),
        ),
        child: SafeArea(
          top: false,
          child: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) {
              if (index == _selectedIndex) return;
              HapticFeedback.selectionClick();
              setState(() => _selectedIndex = index);
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.wifi_find_outlined),
                selectedIcon: Icon(Icons.wifi_find),
                label: 'Map',
              ),
              NavigationDestination(
                icon: Icon(Icons.my_location_outlined),
                selectedIcon: Icon(Icons.my_location),
                label: 'Live',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
