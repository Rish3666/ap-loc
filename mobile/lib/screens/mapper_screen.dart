import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/wifi_scan_record.dart';
import '../services/csv_storage_service.dart';
import '../services/device_service.dart';
import '../services/location_guard_service.dart';
import '../services/preferences_service.dart';
import '../services/supabase_service.dart';
import '../services/wifi_scanner_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ap_list_tile.dart';
import '../widgets/permission_banner.dart';
import '../widgets/scan_controls_bar.dart';

/// Primary `Map` tab for collecting labeled Wi-Fi scan fingerprints.
class MapperScreen extends StatefulWidget {
  const MapperScreen({
    super.key,
    this.preferences,
    this.storage,
    this.locationGuard,
    this.scanner,
    this.deviceService,
    this.supabaseService,
  });

  final PreferencesService? preferences;
  final CsvStorageService? storage;
  final LocationGuardService? locationGuard;
  final WifiScannerService? scanner;
  final DeviceService? deviceService;
  final SupabaseService? supabaseService;

  @override
  State<MapperScreen> createState() => _MapperScreenState();
}

class _MapperScreenState extends State<MapperScreen>
    with WidgetsBindingObserver {
  final TextEditingController _buildingController = TextEditingController();
  final TextEditingController _floorController = TextEditingController();
  final TextEditingController _roomController = TextEditingController();

  final FocusNode _buildingFocus = FocusNode();
  final FocusNode _floorFocus = FocusNode();
  final FocusNode _roomFocus = FocusNode();

  final ValueNotifier<ScanButtonState> _scanState =
      ValueNotifier<ScanButtonState>(ScanButtonState.idle);

  final GlobalKey _exportKey = GlobalKey();

  PreferencesService? _preferences;
  CsvStorageService? _storage;
  LocationGuardService? _locationGuard;
  WifiScannerService? _scanner;
  DeviceService? _deviceService;
  bool _ownsScanner = false;

  LocationGuardStatus _guardStatus = LocationGuardStatus.ready;
  int _burstCount = 1;
  String _selectedSpot = '';

  bool _buildingMissing = false;
  bool _floorMissing = false;
  bool _roomMissing = false;
  String? _statusError;
  String? _syncNote;
  bool _syncOk = false;

  ScanSummary? _latestSummary;
  List<WifiScanRecord> _records = const <WifiScanRecord>[];
  int _totalRows = 0;

  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _preferences = widget.preferences;
    _storage = widget.storage;
    _locationGuard = widget.locationGuard ?? LocationGuardService();
    if (widget.scanner != null) {
      _scanner = widget.scanner;
      _ownsScanner = false;
    } else {
      _scanner = WifiScannerService();
      _ownsScanner = true;
    }
    _deviceService = widget.deviceService ?? DeviceService();

    if (_preferences != null) {
      _applyPreferences(_preferences!);
    }

    unawaited(_bootstrap());
  }

  void _applyPreferences(PreferencesService prefs) {
    _buildingController.text = prefs.building;
    _floorController.text = prefs.floor;
    _burstCount = prefs.burstCount;
  }

  Future<void> _bootstrap() async {
    if (_preferences == null) {
      try {
        final prefs = await PreferencesService.open();
        if (!mounted) return;
        _preferences = prefs;
        setState(() => _applyPreferences(prefs));
      } catch (_) {
        // Leave form empty if preferences cannot initialize.
      }
    }

    if (_storage == null) {
      try {
        final storage = await CsvStorageService.open();
        if (!mounted) return;
        _storage = storage;
      } catch (_) {
        // Storage will report errors when saving if unavailable.
      }
    }

    await Future.wait<void>([
      _refreshGuardStatus(),
      _loadLatestSnapshot(),
    ]);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshGuardStatus());
      _syncCooldownFromTracker();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cooldownTimer?.cancel();
    _cooldownTimer = null;
    final scanner = _scanner;
    if (scanner != null) {
      if (_ownsScanner) {
        unawaited(scanner.dispose());
      } else {
        unawaited(scanner.cancelActiveScan());
      }
    }
    _scanState.dispose();
    _buildingController.dispose();
    _floorController.dispose();
    _roomController.dispose();
    _buildingFocus.dispose();
    _floorFocus.dispose();
    _roomFocus.dispose();
    super.dispose();
  }

  Future<void> _refreshGuardStatus() async {
    final guard = _locationGuard;
    if (guard == null) return;
    try {
      final status = await guard.checkStatus();
      if (!mounted) return;
      if (_guardStatus != status) {
        setState(() => _guardStatus = status);
      }
    } catch (_) {
      // Keep current status on transient platform check failures.
    }
  }

  Future<void> _handlePermissionAction() async {
    final guard = _locationGuard;
    if (guard == null) return;
    if (_guardStatus == LocationGuardStatus.permissionDenied) {
      final updated = await guard.requestPermission();
      if (!mounted) return;
      setState(() => _guardStatus = updated);
    } else if (_guardStatus == LocationGuardStatus.locationServiceOff) {
      await guard.openLocationSettings();
    } else {
      await guard.openAppSettings();
    }
  }

  Future<void> _loadLatestSnapshot() async {
    final storage = _storage;
    if (storage == null) return;
    try {
      final snapshot = await storage.loadLatestScan();
      if (!mounted) return;
      setState(() {
        _records = snapshot.records;
        _latestSummary = snapshot.hasScans ? snapshot.summary : null;
        _totalRows = snapshot.totalRows;
      });
    } catch (_) {
      // Start clean if local CSV cannot be read yet.
    }
  }

  void _onBuildingChanged(String value) {
    final prefs = _preferences;
    if (prefs != null) {
      unawaited(prefs.setBuilding(value));
    }
    if (_buildingMissing && value.trim().isNotEmpty) {
      setState(() => _buildingMissing = false);
    }
  }

  void _onFloorChanged(String value) {
    final prefs = _preferences;
    if (prefs != null) {
      unawaited(prefs.setFloor(value));
    }
    if (_floorMissing && value.trim().isNotEmpty) {
      setState(() => _floorMissing = false);
    }
  }

  void _onRoomChanged(String value) {
    if (_roomMissing && value.trim().isNotEmpty) {
      setState(() => _roomMissing = false);
    }
  }

  void _onSpotToggled(String spot) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedSpot = _selectedSpot == spot ? '' : spot;
    });
  }

  void _onBurstChanged(int count) {
    final normalized = count == 3 ? 3 : 1;
    setState(() => _burstCount = normalized);
    final prefs = _preferences;
    if (prefs != null) {
      unawaited(prefs.setBurstCount(normalized));
    }
  }

  void _syncCooldownFromTracker() {
    final scanner = _scanner;
    if (scanner == null) return;
    final remaining = scanner.throttleTracker.cooldownRemaining();
    if (remaining > Duration.zero) {
      _startCooldownTimer(remaining);
    }
  }

  void _startCooldownTimer(Duration initialRemaining) {
    _cooldownTimer?.cancel();
    final initialSeconds = _ceilSeconds(initialRemaining);
    if (initialSeconds <= 0) {
      if (!_scanState.value.isScanning) {
        _scanState.value = ScanButtonState.idle;
      }
      return;
    }

    if (_statusError != null && mounted) {
      setState(() => _statusError = null);
    } else {
      _statusError = null;
    }

    // Update only the ValueNotifier so text inputs and list never rebuild on ticks.
    _scanState.value = ScanButtonState(
      isScanning: false,
      burstStep: 0,
      burstTotal: _burstCount,
      cooldownSeconds: initialSeconds,
    );

    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final scanner = _scanner;
      final remaining = scanner == null
          ? Duration.zero
          : scanner.throttleTracker.cooldownRemaining();
      final seconds = _ceilSeconds(remaining);
      if (seconds <= 0) {
        timer.cancel();
        _cooldownTimer = null;
        _scanState.value = ScanButtonState.idle;
        return;
      }
      _scanState.value = ScanButtonState(
        isScanning: false,
        burstStep: 0,
        burstTotal: _burstCount,
        cooldownSeconds: seconds,
      );
    });
  }

  int _ceilSeconds(Duration duration) {
    if (duration <= Duration.zero) return 0;
    return (duration.inMilliseconds + 999) ~/ 1000;
  }

  Future<void> _handleScan() async {
    final building = _buildingController.text.trim();
    final floor = _floorController.text.trim();
    final room = _roomController.text.trim();

    final missingBuilding = building.isEmpty;
    final missingFloor = floor.isEmpty;
    final missingRoom = room.isEmpty;

    if (missingBuilding || missingFloor || missingRoom) {
      setState(() {
        _buildingMissing = missingBuilding;
        _floorMissing = missingFloor;
        _roomMissing = missingRoom;
      });
      if (missingBuilding) {
        _buildingFocus.requestFocus();
      } else if (missingFloor) {
        _floorFocus.requestFocus();
      } else {
        _roomFocus.requestFocus();
      }
      return;
    }

    FocusScope.of(context).unfocus();

    final scanner = _scanner;
    final storage = _storage;
    if (scanner == null || storage == null) {
      setState(() => _statusError = 'Scan timed out. Try again.');
      return;
    }

    if (_scanState.value.isScanning) return;

    final cooldown = scanner.throttleTracker.cooldownRemaining();
    if (cooldown > Duration.zero) {
      _startCooldownTimer(cooldown);
      return;
    }

    await _refreshGuardStatus();
    if (!mounted) return;
    if (!_guardStatus.isReady) {
      return;
    }

    HapticFeedback.lightImpact();

    final targetBurst = _burstCount == 3 ? 3 : 1;
    if (_buildingMissing ||
        _floorMissing ||
        _roomMissing ||
        _statusError != null) {
      setState(() {
        _buildingMissing = false;
        _floorMissing = false;
        _roomMissing = false;
        _statusError = null;
      });
    }

    _scanState.value = ScanButtonState(
      isScanning: true,
      burstStep: targetBurst > 1 ? 1 : 0,
      burstTotal: targetBurst,
      cooldownSeconds: 0,
    );

    final deviceModel = await (_deviceService?.getDeviceModel() ??
        Future<String>.value('Android'));
    if (!mounted) return;

    var persistedAny = false;
    ScanSummary? latestBurstSummary;
    final outcome = await scanner.scan(
      deviceModel: deviceModel,
      building: building,
      floor: floor,
      room: room,
      spot: _selectedSpot,
      burstCount: targetBurst,
      onProgress: (step, total) {
        if (!mounted) return;
        _scanState.value = ScanButtonState(
          isScanning: true,
          burstStep: step,
          burstTotal: total,
          cooldownSeconds: 0,
        );
      },
      onScanComplete: (scanRecords, step, total) async {
        final savedCount = await storage.appendScan(scanRecords);
        final summary = ScanSummary.fromRecords(scanRecords);
        latestBurstSummary = summary;
        if (savedCount > 0) {
          persistedAny = true;
        }
        String? nextSyncNote = _syncNote;
        var nextSyncOk = _syncOk;
        final cloud = widget.supabaseService;
        if (cloud != null && scanRecords.isNotEmpty) {
          try {
            await cloud.uploadScanRecords(scanRecords);
            nextSyncNote = 'Synced';
            nextSyncOk = true;
          } catch (_) {
            nextSyncNote = 'Saved offline';
            nextSyncOk = false;
          }
        }
        if (!mounted) return;
        setState(() {
          _latestSummary = summary;
          _records = summary.records;
          _syncNote = nextSyncNote;
          _syncOk = nextSyncOk;
          if (savedCount > 0) {
            _totalRows += savedCount;
          }
        });
      },
    );

    if (!mounted) return;

    switch (outcome.status) {
      case ScanOutcomeStatus.success:
        HapticFeedback.mediumImpact();
        _scanState.value = ScanButtonState.idle;
        if (persistedAny) {
          await _loadLatestSnapshot();
        } else {
          setState(() {
            _latestSummary = latestBurstSummary ?? outcome.summary;
            _records = (latestBurstSummary ?? outcome.summary).records;
          });
        }
      case ScanOutcomeStatus.throttled:
        if (persistedAny) {
          await _loadLatestSnapshot();
          if (!mounted) return;
        }
        _startCooldownTimer(outcome.cooldownRemaining);
      case ScanOutcomeStatus.permissionError:
        _scanState.value = ScanButtonState.idle;
        await _refreshGuardStatus();
        if (!mounted) return;
        setState(() {
          _statusError = outcome.errorMessage ?? 'Location access needed';
        });
      case ScanOutcomeStatus.timeout:
      case ScanOutcomeStatus.failed:
        _scanState.value = ScanButtonState.idle;
        if (persistedAny) {
          await _loadLatestSnapshot();
          if (!mounted) return;
        }
        setState(() {
          _statusError = outcome.errorMessage ?? 'Scan timed out. Try again.';
        });
      case ScanOutcomeStatus.cancelled:
        _scanState.value = ScanButtonState.idle;
        if (persistedAny) {
          await _loadLatestSnapshot();
        }
    }
  }

  Future<void> _handleUndo() async {
    final storage = _storage;
    if (storage == null) return;
    try {
      final result = await storage.undoLastScan();
      if (!mounted) return;
      if (!result.didUndo) {
        _showSnack('No scans yet');
        return;
      }
      setState(() {
        _records = result.previousScanRecords;
        _latestSummary = result.previousScanRecords.isEmpty
            ? null
            : ScanSummary.fromRecords(result.previousScanRecords);
        _totalRows = result.totalRows;
        _statusError = null;
        _syncNote = null;
        _syncOk = false;
      });
      _showSnack('Removed last scan');
    } catch (_) {
      if (!mounted) return;
      _showSnack('Scan timed out. Try again.');
    }
  }

  Future<void> _handleExport() async {
    final storage = _storage;
    if (storage == null) return;
    try {
      final renderBox =
          _exportKey.currentContext?.findRenderObject() as RenderBox?;
      final origin = renderBox == null
          ? null
          : renderBox.localToGlobal(Offset.zero) & renderBox.size;
      final result = await storage.shareCsv(
        subject: 'Campus Mapper Wi-Fi Scans',
        sharePositionOrigin: origin,
      );
      if (!mounted) return;
      if (result == null) {
        _showSnack('No scans yet');
      }
    } catch (_) {
      if (!mounted) return;
      _showSnack('No scans yet');
    }
  }

  void _showSnack(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPad = width >= AppSpacing.wideBreakpoint
        ? AppSpacing.lg
        : AppSpacing.md;
    final textScale = MediaQuery.textScalerOf(context).scale(1);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Column(
        children: [
          Expanded(
            child: SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSpacing.maxContentWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TopBar(
                        horizontalPad: horizontalPad,
                        hasScans: _totalRows > 0,
                        scanStateListenable: _scanState,
                        exportKey: _exportKey,
                        onUndo: _handleUndo,
                        onExport: _handleExport,
                      ),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxHeight: constraints.maxHeight * 0.72,
                                  ),
                                  child: SingleChildScrollView(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: horizontalPad,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        if (!_guardStatus.isReady) ...[
                                          PermissionBanner(
                                            status: _guardStatus,
                                            onAction: _handlePermissionAction,
                                          ),
                                          const SizedBox(
                                            height: AppSpacing.gap,
                                          ),
                                        ],
                                        _LocationInputs(
                                          buildingController:
                                              _buildingController,
                                          floorController: _floorController,
                                          roomController: _roomController,
                                          buildingFocus: _buildingFocus,
                                          floorFocus: _floorFocus,
                                          roomFocus: _roomFocus,
                                          buildingMissing: _buildingMissing,
                                          floorMissing: _floorMissing,
                                          roomMissing: _roomMissing,
                                          selectedSpot: _selectedSpot,
                                          onBuildingChanged: _onBuildingChanged,
                                          onFloorChanged: _onFloorChanged,
                                          onRoomChanged: _onRoomChanged,
                                          onSpotToggled: _onSpotToggled,
                                        ),
                                        const SizedBox(height: AppSpacing.gap),
                                        ValueListenableBuilder<ScanButtonState>(
                                          valueListenable: _scanState,
                                          builder: (context, scanState, _) {
                                            return _StatusStrip(
                                              summary: _latestSummary,
                                              syncNote: _syncNote,
                                              syncOk: _syncOk,
                                              isThrottled: scanState.isCooldown,
                                              cooldownSeconds:
                                                  scanState.cooldownSeconds,
                                              errorMessage: _statusError,
                                              canRetry:
                                                  _guardStatus.isReady &&
                                                  !scanState.isScanning &&
                                                  !scanState.isCooldown,
                                              onRetry: _handleScan,
                                            );
                                          },
                                        ),
                                        if (_records.isNotEmpty) ...[
                                          const SizedBox(
                                            height: AppSpacing.gap,
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: AppSpacing.xs,
                                            ),
                                            child: Row(
                                              children: [
                                                const Expanded(
                                                  child: Text(
                                                    'Recent',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color: AppColors
                                                          .textSecondary,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(
                                                  width: AppSpacing.sm,
                                                ),
                                                Text(
                                                  '${_records.length} AP',
                                                  maxLines: 1,
                                                  style: monoStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w500,
                                                    color:
                                                        AppColors.textSecondary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: _records.isEmpty
                                      ? _EmptyScanState(
                                          horizontalPad: horizontalPad,
                                        )
                                      : Padding(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: horizontalPad,
                                          ),
                                          child: DecoratedBox(
                                            decoration: const BoxDecoration(
                                              color: AppColors.surface,
                                              borderRadius:
                                                  BorderRadius.vertical(
                                                    top: Radius.circular(
                                                      AppSpacing.radiusMd,
                                                    ),
                                                  ),
                                              border: Border(
                                                top: BorderSide(
                                                  color:
                                                      AppColors.borderHairline,
                                                  width: 1,
                                                ),
                                                left: BorderSide(
                                                  color:
                                                      AppColors.borderHairline,
                                                  width: 1,
                                                ),
                                                right: BorderSide(
                                                  color:
                                                      AppColors.borderHairline,
                                                  width: 1,
                                                ),
                                              ),
                                            ),
                                            child: ClipRRect(
                                              borderRadius:
                                                  const BorderRadius.vertical(
                                                    top: Radius.circular(
                                                      AppSpacing.radiusMd - 1,
                                                    ),
                                                  ),
                                              child: ListView.builder(
                                                itemExtent: textScale > 1.3
                                                    ? null
                                                    : AppSpacing.listItemExtent,
                                                padding: EdgeInsets.zero,
                                                itemCount: _records.length,
                                                itemBuilder: (context, index) {
                                                  return ApListTile(
                                                    record: _records[index],
                                                  );
                                                },
                                              ),
                                            ),
                                          ),
                                        ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          ScanControlsBar(
            scanStateListenable: _scanState,
            burstCount: _burstCount,
            enabled: _guardStatus.isReady,
            onBurstChanged: _onBurstChanged,
            onScan: _handleScan,
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.horizontalPad,
    required this.hasScans,
    required this.scanStateListenable,
    required this.exportKey,
    required this.onUndo,
    required this.onExport,
  });

  final double horizontalPad;
  final bool hasScans;
  final ValueNotifier<ScanButtonState> scanStateListenable;
  final GlobalKey exportKey;
  final VoidCallback onUndo;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);

    final titleWidget = const Text(
      'Map',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w500,
        height: 1.3,
        color: AppColors.textPrimary,
      ),
    );

    final actions = ValueListenableBuilder<ScanButtonState>(
      valueListenable: scanStateListenable,
      builder: (context, scanState, _) {
        final canMutate = hasScans && !scanState.isScanning;
        return Wrap(
          alignment: WrapAlignment.end,
          spacing: AppSpacing.sm,
          runSpacing: 0,
          children: [
            _TopBarActionButton(
              icon: Icons.undo,
              label: 'Undo',
              onPressed: canMutate ? onUndo : null,
            ),
            KeyedSubtree(
              key: exportKey,
              child: _TopBarActionButton(
                icon: Icons.ios_share,
                label: 'Export',
                onPressed: canMutate ? onExport : null,
              ),
            ),
          ],
        );
      },
    );

    if (textScale > 1.3) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          horizontalPad,
          AppSpacing.sm,
          horizontalPad,
          AppSpacing.xs,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            titleWidget,
            const SizedBox(height: AppSpacing.xs),
            Align(alignment: Alignment.centerRight, child: actions),
          ],
        ),
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: horizontalPad),
        child: Row(
          children: [
            Expanded(child: titleWidget),
            const SizedBox(width: AppSpacing.sm),
            actions,
          ],
        ),
      ),
    );
  }
}

class _TopBarActionButton extends StatelessWidget {
  const _TopBarActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: TextButton.styleFrom(
        minimumSize: const Size(72, AppSpacing.targetMin),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        foregroundColor: AppColors.textPrimary,
        disabledForegroundColor: AppColors.disabledFg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        textStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          height: 1.25,
        ),
      ),
    );
  }
}

class _LocationInputs extends StatelessWidget {
  const _LocationInputs({
    required this.buildingController,
    required this.floorController,
    required this.roomController,
    required this.buildingFocus,
    required this.floorFocus,
    required this.roomFocus,
    required this.buildingMissing,
    required this.floorMissing,
    required this.roomMissing,
    required this.selectedSpot,
    required this.onBuildingChanged,
    required this.onFloorChanged,
    required this.onRoomChanged,
    required this.onSpotToggled,
  });

  final TextEditingController buildingController;
  final TextEditingController floorController;
  final TextEditingController roomController;
  final FocusNode buildingFocus;
  final FocusNode floorFocus;
  final FocusNode roomFocus;
  final bool buildingMissing;
  final bool floorMissing;
  final bool roomMissing;
  final String selectedSpot;
  final ValueChanged<String> onBuildingChanged;
  final ValueChanged<String> onFloorChanged;
  final ValueChanged<String> onRoomChanged;
  final ValueChanged<String> onSpotToggled;

  InputDecoration _fieldDecoration({
    required String label,
    required bool hasError,
  }) {
    return InputDecoration(
      labelText: label,
      errorText: hasError ? 'Required' : null,
      fillColor: AppColors.surface,
      filled: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: buildingController,
                focusNode: buildingFocus,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                onChanged: onBuildingChanged,
                onSubmitted: (_) => floorFocus.requestFocus(),
                style: const TextStyle(
                  fontSize: 15,
                  color: AppColors.textPrimary,
                ),
                decoration: _fieldDecoration(
                  label: 'Building',
                  hasError: buildingMissing,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.gap),
            Expanded(
              flex: 2,
              child: TextField(
                controller: floorController,
                focusNode: floorFocus,
                textInputAction: TextInputAction.next,
                onChanged: onFloorChanged,
                onSubmitted: (_) => roomFocus.requestFocus(),
                style: const TextStyle(
                  fontSize: 15,
                  color: AppColors.textPrimary,
                ),
                decoration: _fieldDecoration(
                  label: 'Floor',
                  hasError: floorMissing,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.gap),
        TextField(
          controller: roomController,
          focusNode: roomFocus,
          textInputAction: TextInputAction.done,
          onChanged: onRoomChanged,
          onSubmitted: (_) => FocusScope.of(context).unfocus(),
          style: const TextStyle(fontSize: 15, color: AppColors.textPrimary),
          decoration: _fieldDecoration(
            label: 'Room',
            hasError: roomMissing,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: 0,
          children: [
            const Padding(
              padding: EdgeInsets.only(right: AppSpacing.xs),
              child: Text(
                'Spot',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            for (final spot in WifiScanRecord.spotOptions)
              _SpotChip(
                label: spot,
                selected: selectedSpot == spot,
                onTap: () => onSpotToggled(spot),
              ),
          ],
        ),
      ],
    );
  }
}

class _SpotChip extends StatelessWidget {
  const _SpotChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bgColor = selected ? AppColors.accentEmeraldBg : AppColors.surface;
    final borderColor = selected
        ? AppColors.accentEmerald
        : AppColors.borderHairline;
    final textColor = selected
        ? AppColors.accentEmerald
        : AppColors.textSecondary;

    return Semantics(
      button: true,
      selected: selected,
      label: 'Spot $label',
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppSpacing.targetMin,
          minWidth: AppSpacing.targetMin,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: Center(
              widthFactor: 1,
              child: Container(
                constraints: const BoxConstraints(minHeight: 36),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.gap,
                  vertical: AppSpacing.xs + 2,
                ),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  border: Border.all(color: borderColor, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (selected) ...[
                      const Icon(
                        Icons.check,
                        size: 16,
                        color: AppColors.accentEmerald,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                    ],
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        height: 1.2,
                        color: textColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusStrip extends StatelessWidget {
  const _StatusStrip({
    required this.summary,
    this.syncNote,
    this.syncOk = false,
    required this.isThrottled,
    required this.cooldownSeconds,
    required this.errorMessage,
    required this.canRetry,
    required this.onRetry,
  });

  final ScanSummary? summary;
  final String? syncNote;
  final bool syncOk;
  final bool isThrottled;
  final int cooldownSeconds;
  final String? errorMessage;
  final bool canRetry;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);

    if (isThrottled && cooldownSeconds > 0) {
      return Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gap,
            vertical: AppSpacing.sm + 2,
          ),
          decoration: BoxDecoration(
            color: AppColors.accentAmberBg,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            border: Border.all(color: AppColors.accentAmber, width: 1),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.timer_outlined,
                  size: 18,
                  color: AppColors.accentAmber,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'Wait ${cooldownSeconds}s',
                        style: monoStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.accentAmber,
                          height: 1.3,
                        ),
                      ),
                      const TextSpan(
                        text: ' · ${WifiScannerService.throttleTip}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          height: 1.3,
                          color: AppColors.accentAmber,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (errorMessage != null) {
      final messageRow = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.error_outline,
              size: 18,
              color: AppColors.accentCoral,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              errorMessage!,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.25,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      );

      final retryButton = TextButton(
        onPressed: canRetry ? onRetry : null,
        style: TextButton.styleFrom(
          foregroundColor: AppColors.accentCoral,
          disabledForegroundColor: AppColors.disabledFg,
          minimumSize: const Size(56, AppSpacing.targetMin),
        ),
        child: const Text('Retry'),
      );

      return Semantics(
        liveRegion: true,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.gap,
            vertical: textScale > 1.3 ? AppSpacing.sm : 2,
          ),
          decoration: BoxDecoration(
            color: AppColors.accentCoralBg,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            border: Border.all(color: AppColors.accentCoral, width: 1),
          ),
          child: textScale > 1.3
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    messageRow,
                    Align(
                      alignment: Alignment.centerRight,
                      child: retryButton,
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: messageRow),
                    retryButton,
                  ],
                ),
        ),
      );
    }

    final current = summary;
    if (current == null) {
      return const SizedBox.shrink();
    }

    final hasResults = current.savedCount > 0;
    final accent = hasResults
        ? AppColors.accentEmerald
        : AppColors.textSecondary;
    final bg = hasResults ? AppColors.accentEmeraldBg : AppColors.surfaceRaised;

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gap,
          vertical: AppSpacing.sm + 2,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          border: Border.all(color: AppColors.borderHairline, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  hasResults ? Icons.check_circle_outline : Icons.wifi_off_outlined,
                  size: 16,
                  color: accent,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    current.formatReadout(),
                    maxLines: textScale > 1.3 ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: monoStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            if (syncNote != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                syncNote!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: syncOk ? AppColors.accentEmerald : AppColors.accentAmber,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyScanState extends StatelessWidget {
  const _EmptyScanState({required this.horizontalPad});

  final double horizontalPad;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPad,
        vertical: AppSpacing.md,
      ),
      child: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.wifi_outlined, size: 32, color: AppColors.textHint),
            SizedBox(height: AppSpacing.sm),
            Text(
              'No scans yet',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                height: 1.35,
                color: AppColors.textPrimary,
              ),
            ),
            SizedBox(height: AppSpacing.xs),
            Text(
              'Enter location labels and tap Scan.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                height: 1.3,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
