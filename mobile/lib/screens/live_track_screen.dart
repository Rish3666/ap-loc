import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/device_service.dart';
import '../services/location_guard_service.dart';
import '../services/supabase_service.dart';
import '../services/wifi_scanner_service.dart';
import '../theme/app_theme.dart';
import '../widgets/permission_banner.dart';

/// Phase 2 `Live` tab querying Supabase `public.access_points` directly.
class LiveTrackScreen extends StatefulWidget {
  const LiveTrackScreen({
    super.key,
    this.locationGuard,
    this.scanner,
    this.deviceService,
    this.supabaseService,
  });

  final LocationGuardService? locationGuard;
  final WifiScannerService? scanner;
  final DeviceService? deviceService;
  final SupabaseService? supabaseService;

  @override
  State<LiveTrackScreen> createState() => _LiveTrackScreenState();
}

class _LiveTrackScreenState extends State<LiveTrackScreen>
    with WidgetsBindingObserver {
  LocationGuardService? _locationGuard;
  WifiScannerService? _scanner;
  DeviceService? _deviceService;
  bool _ownsScanner = false;

  LocationGuardStatus _guardStatus = LocationGuardStatus.ready;
  bool _isLocating = false;
  bool _didSearch = false;
  int _cooldownSeconds = 0;
  Timer? _cooldownTimer;

  LocateMatch? _match;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _locationGuard = widget.locationGuard ?? LocationGuardService();
    if (widget.scanner != null) {
      _scanner = widget.scanner;
      _ownsScanner = false;
    } else {
      _scanner = WifiScannerService();
      _ownsScanner = true;
    }
    _deviceService = widget.deviceService ?? DeviceService();

    unawaited(_refreshGuardStatus());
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

  void _syncCooldownFromTracker() {
    final scanner = _scanner;
    if (scanner == null) return;
    final remaining = scanner.throttleTracker.cooldownRemaining();
    if (remaining > Duration.zero) {
      _startCooldownTimer(remaining);
    }
  }

  int _ceilSeconds(Duration duration) {
    if (duration <= Duration.zero) return 0;
    return (duration.inMilliseconds + 999) ~/ 1000;
  }

  void _startCooldownTimer(Duration initialRemaining) {
    _cooldownTimer?.cancel();
    final initialSeconds = _ceilSeconds(initialRemaining);
    if (initialSeconds <= 0) {
      if (mounted && _cooldownSeconds != 0) {
        setState(() => _cooldownSeconds = 0);
      }
      return;
    }

    setState(() {
      _isLocating = false;
      _errorMessage = null;
      _cooldownSeconds = initialSeconds;
    });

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
        setState(() => _cooldownSeconds = 0);
        return;
      }
      setState(() => _cooldownSeconds = seconds);
    });
  }

  Future<void> _handleLocate() async {
    final scanner = _scanner;
    final cloud = widget.supabaseService;
    if (scanner == null) return;
    if (_isLocating) return;

    final cooldown = scanner.throttleTracker.cooldownRemaining();
    if (cooldown > Duration.zero) {
      _startCooldownTimer(cooldown);
      return;
    }

    await _refreshGuardStatus();
    if (!mounted || !_guardStatus.isReady) return;

    if (cloud == null) {
      setState(() => _errorMessage = 'Could not reach server.');
      return;
    }

    HapticFeedback.lightImpact();
    setState(() {
      _isLocating = true;
      _errorMessage = null;
    });

    final deviceModel = await (_deviceService?.getDeviceModel() ??
        Future<String>.value('Android'));
    if (!mounted) return;

    final outcome = await scanner.scan(
      deviceModel: deviceModel,
      building: 'LIVE',
      floor: 'LIVE',
      room: 'LIVE',
      spot: '',
      burstCount: 1,
    );

    if (!mounted) return;

    switch (outcome.status) {
      case ScanOutcomeStatus.success:
        try {
          final match = await cloud.locateScan(outcome.records);
          if (!mounted) return;
          HapticFeedback.mediumImpact();
          setState(() {
            _isLocating = false;
            _didSearch = true;
            _match = match;
            _errorMessage = null;
          });
        } on SupabaseException catch (exc) {
          if (!mounted) return;
          setState(() {
            _isLocating = false;
            _errorMessage = exc.message;
          });
        } catch (_) {
          if (!mounted) return;
          setState(() {
            _isLocating = false;
            _errorMessage = 'Could not reach server.';
          });
        }
      case ScanOutcomeStatus.throttled:
        _startCooldownTimer(outcome.cooldownRemaining);
      case ScanOutcomeStatus.permissionError:
        setState(() {
          _isLocating = false;
          _errorMessage = outcome.errorMessage ?? 'Location access needed';
        });
        await _refreshGuardStatus();
      case ScanOutcomeStatus.timeout:
      case ScanOutcomeStatus.failed:
        setState(() {
          _isLocating = false;
          _errorMessage = outcome.errorMessage ?? 'Scan timed out. Try again.';
        });
      case ScanOutcomeStatus.cancelled:
        setState(() => _isLocating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPad = width >= AppSpacing.wideBreakpoint
        ? AppSpacing.lg
        : AppSpacing.md;
    final isThrottled = !_isLocating && _cooldownSeconds > 0;
    final canLocate = _guardStatus.isReady && !_isLocating && !isThrottled;

    return Column(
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
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                        child: const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Live',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              height: 1.3,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!_guardStatus.isReady) ...[
                              PermissionBanner(
                                status: _guardStatus,
                                onAction: _handlePermissionAction,
                              ),
                              const SizedBox(height: AppSpacing.gap),
                            ],
                            if (isThrottled) ...[
                              _LiveThrottleBanner(seconds: _cooldownSeconds),
                              const SizedBox(height: AppSpacing.gap),
                            ],
                            if (_errorMessage != null) ...[
                              _LiveErrorBanner(
                                message: _errorMessage!,
                                canRetry: canLocate,
                                onRetry: _handleLocate,
                              ),
                              const SizedBox(height: AppSpacing.gap),
                            ],
                            const SizedBox(height: AppSpacing.md),
                            if (_match != null)
                              _LocateResultCard(match: _match!)
                            else if (_didSearch)
                              const _LiveEmptyState(
                                icon: Icons.location_searching_outlined,
                                title: 'No match found',
                                subtitle: 'Map this room first.',
                              )
                            else
                              const _LiveEmptyState(
                                icon: Icons.my_location_outlined,
                                title: 'Live tracking',
                                subtitle: 'Tap Locate to find your room.',
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(
              top: BorderSide(color: AppColors.borderHairline, width: 1),
            ),
          ),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.maxContentWidth,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPad,
                  vertical: AppSpacing.gap,
                ),
                child: _LocateButton(
                  isLocating: _isLocating,
                  cooldownSeconds: _cooldownSeconds,
                  enabled: canLocate,
                  onPressed: _handleLocate,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LocateResultCard extends StatelessWidget {
  const _LocateResultCard({required this.match});

  final LocateMatch match;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg, String label) = switch (match.confidence) {
      'high' => (AppColors.accentEmerald, AppColors.accentEmeraldBg, 'High'),
      'medium' => (AppColors.accentAmber, AppColors.accentAmberBg, 'Medium'),
      _ => (AppColors.accentCoral, AppColors.accentCoralBg, 'Low'),
    };
    final marginText = match.marginDbm == null
        ? 'single AP'
        : '+${match.marginDbm} dB';
    final prefix = match.matchedBssid.toUpperCase();

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.borderHairline, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Room',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  border: Border.all(color: fg, width: 1),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            match.room,
            style: const TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.w600,
              height: 1.1,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${match.building} · Floor ${match.floor}',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              Text(
                prefix,
                style: monoStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                marginText,
                style: monoStyle(fontSize: 12, color: fg),
              ),
              if (match.isSharedZone)
                const Text(
                  'Shared zone',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.accentAmber,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LiveEmptyState extends StatelessWidget {
  const _LiveEmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg * 2),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 48, color: AppColors.textHint),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              height: 1.3,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w400,
              height: 1.35,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveThrottleBanner extends StatelessWidget {
  const _LiveThrottleBanner({required this.seconds});

  final int seconds;

  @override
  Widget build(BuildContext context) {
    return Container(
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
                    text: 'Wait ${seconds}s',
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
    );
  }
}

class _LiveErrorBanner extends StatelessWidget {
  const _LiveErrorBanner({
    required this.message,
    required this.canRetry,
    required this.onRetry,
  });

  final String message;
  final bool canRetry;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gap,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.accentCoralBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: AppColors.accentCoral, width: 1),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline,
            size: 18,
            color: AppColors.accentCoral,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          TextButton(
            onPressed: canRetry ? onRetry : null,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.accentCoral,
              minimumSize: const Size(56, AppSpacing.targetMin),
            ),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _LocateButton extends StatelessWidget {
  const _LocateButton({
    required this.isLocating,
    required this.cooldownSeconds,
    required this.enabled,
    required this.onPressed,
  });

  final bool isLocating;
  final int cooldownSeconds;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (isLocating) {
      return FilledButton(
        onPressed: null,
        style: FilledButton.styleFrom(
          minimumSize: const Size(double.infinity, AppSpacing.ctaHeight),
          disabledBackgroundColor: AppColors.disabledBg,
          disabledForegroundColor: AppColors.disabledFg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            side: const BorderSide(color: AppColors.borderHairline, width: 1),
          ),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.accentEmerald,
              ),
            ),
            SizedBox(width: AppSpacing.sm),
            Text('Locating…'),
          ],
        ),
      );
    }

    if (cooldownSeconds > 0) {
      return FilledButton(
        onPressed: null,
        style: FilledButton.styleFrom(
          minimumSize: const Size(double.infinity, AppSpacing.ctaHeight),
          disabledBackgroundColor: AppColors.accentAmberBg,
          disabledForegroundColor: AppColors.accentAmber,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            side: const BorderSide(color: AppColors.accentAmber, width: 1),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.timer_outlined, size: 18, color: AppColors.accentAmber),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Wait ${cooldownSeconds}s',
              style: monoStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.accentAmber,
              ),
            ),
          ],
        ),
      );
    }

    return FilledButton.icon(
      onPressed: enabled ? onPressed : null,
      icon: const Icon(Icons.my_location_outlined, size: 20),
      label: const Text('Locate', maxLines: 1, overflow: TextOverflow.ellipsis),
      style: FilledButton.styleFrom(
        minimumSize: const Size(double.infinity, AppSpacing.ctaHeight),
        backgroundColor: AppColors.accentEmerald,
        foregroundColor: AppColors.onAccent,
        disabledBackgroundColor: AppColors.disabledBg,
        disabledForegroundColor: AppColors.disabledFg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
      ),
    );
  }
}
