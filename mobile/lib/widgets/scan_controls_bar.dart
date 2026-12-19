import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Scoped state snapshot for the primary scan CTA so countdown ticks avoid
/// rebuilding the rest of the screen.
class ScanButtonState {
  const ScanButtonState({
    required this.isScanning,
    required this.burstStep,
    required this.burstTotal,
    required this.cooldownSeconds,
  });

  static const ScanButtonState idle = ScanButtonState(
    isScanning: false,
    burstStep: 0,
    burstTotal: 1,
    cooldownSeconds: 0,
  );

  final bool isScanning;
  final int burstStep;
  final int burstTotal;
  final int cooldownSeconds;

  bool get isCooldown => !isScanning && cooldownSeconds > 0;
}

/// Bottom thumb-zone control dock containing the `1x` / `3x` burst toggle
/// and the primary `Scan` button. Secondary `Undo` / `Export` actions live
/// in the `Map` top bar per `.planning/UI-SPEC.md`.
class ScanControlsBar extends StatelessWidget {
  const ScanControlsBar({
    super.key,
    required this.scanStateListenable,
    required this.burstCount,
    required this.onBurstChanged,
    required this.onScan,
    this.enabled = true,
  });

  final ValueNotifier<ScanButtonState> scanStateListenable;
  final int burstCount;
  final ValueChanged<int> onBurstChanged;
  final VoidCallback onScan;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final horizontalPad =
        MediaQuery.sizeOf(context).width >= AppSpacing.wideBreakpoint
        ? AppSpacing.lg
        : AppSpacing.md;

    return Container(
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
            child: ValueListenableBuilder<ScanButtonState>(
              valueListenable: scanStateListenable,
              builder: (context, scanState, _) {
                return Row(
                  children: [
                    _BurstToggle(
                      selected: burstCount,
                      enabled: !scanState.isScanning,
                      onChanged: onBurstChanged,
                    ),
                    const SizedBox(width: AppSpacing.gap),
                    Expanded(
                      child: _PrimaryScanButton(
                        state: scanState,
                        enabled: enabled,
                        onPressed: onScan,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _BurstToggle extends StatelessWidget {
  const _BurstToggle({
    required this.selected,
    required this.enabled,
    required this.onChanged,
  });

  final int selected;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.canvas,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: AppColors.borderHairline, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _BurstSegment(
            label: '1x',
            value: 1,
            selected: selected == 1,
            enabled: enabled,
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(1);
            },
          ),
          const SizedBox(width: 2),
          _BurstSegment(
            label: '3x',
            value: 3,
            selected: selected == 3,
            enabled: enabled,
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(3);
            },
          ),
        ],
      ),
    );
  }
}

class _BurstSegment extends StatelessWidget {
  const _BurstSegment({
    required this.label,
    required this.value,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final int value;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor = selected
        ? (enabled ? AppColors.accentEmerald : AppColors.outlineControl)
        : Colors.transparent;
    final bgColor = selected
        ? (enabled ? AppColors.accentEmeraldBg : AppColors.disabledBg)
        : Colors.transparent;
    final fgColor = selected
        ? (enabled ? AppColors.accentEmerald : AppColors.disabledFg)
        : (enabled ? AppColors.textSecondary : AppColors.disabledFg);

    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: value == 1 ? 'Single scan' : 'Burst 3 scans',
      child: Material(
        color: bgColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm - 1),
          side: BorderSide(color: borderColor, width: 1),
        ),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm - 1),
          child: Container(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.targetMin,
              minHeight: AppSpacing.targetMin,
            ),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Text(
              label,
              style: monoStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: fgColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PrimaryScanButton extends StatelessWidget {
  const _PrimaryScanButton({
    required this.state,
    required this.enabled,
    required this.onPressed,
  });

  final ScanButtonState state;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (state.isScanning) {
      final label = state.cooldownSeconds > 0
          ? (state.burstTotal > 1 && state.burstStep > 0
                ? 'Wait ${state.cooldownSeconds}s (${state.burstStep}/${state.burstTotal})'
                : 'Wait ${state.cooldownSeconds}s')
          : (state.burstTotal > 1 && state.burstStep > 0
                ? 'Scan ${state.burstStep} of ${state.burstTotal}…'
                : 'Scanning…');

      return FilledButton(
        onPressed: null,
        style: FilledButton.styleFrom(
          minimumSize: const Size(120, AppSpacing.ctaHeight),
          disabledBackgroundColor: AppColors.disabledBg,
          disabledForegroundColor: AppColors.disabledFg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            side: const BorderSide(color: AppColors.borderHairline, width: 1),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.accentEmerald,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: state.burstTotal > 1
                    ? monoStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      )
                    : const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: AppColors.disabledFg,
                      ),
              ),
            ),
          ],
        ),
      );
    }

    if (state.isCooldown) {
      return FilledButton(
        onPressed: null,
        style: FilledButton.styleFrom(
          minimumSize: const Size(120, AppSpacing.ctaHeight),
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
            const Icon(
              Icons.timer_outlined,
              size: 18,
              color: AppColors.accentAmber,
            ),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                'Wait ${state.cooldownSeconds}s',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: monoStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.accentAmber,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return FilledButton.icon(
      onPressed: enabled ? onPressed : null,
      icon: const Icon(Icons.wifi_find_outlined, size: 20),
      label: const Text('Scan', maxLines: 1, overflow: TextOverflow.ellipsis),
      style: FilledButton.styleFrom(
        minimumSize: const Size(120, AppSpacing.ctaHeight),
        backgroundColor: AppColors.accentEmerald,
        foregroundColor: AppColors.onAccent,
        disabledBackgroundColor: AppColors.disabledBg,
        disabledForegroundColor: AppColors.disabledFg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
        textStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          height: 1.2,
        ),
      ),
    );
  }
}
