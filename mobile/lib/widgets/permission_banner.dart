import 'package:material_ui/material_ui.dart';

import '../services/location_guard_service.dart';
import '../theme/app_theme.dart';

/// Inline dark fix banner shown only when Location permission or toggle blocks scanning.
class PermissionBanner extends StatelessWidget {
  const PermissionBanner({
    super.key,
    required this.status,
    required this.onAction,
  });

  final LocationGuardStatus status;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    if (status.isReady) {
      return const SizedBox.shrink();
    }

    final isLargeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final actionButton = FilledButton(
      onPressed: onAction,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accentCoral,
        foregroundColor: AppColors.onAccent,
        minimumSize: const Size(72, AppSpacing.targetMin),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gap),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        textStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          height: 1.2,
        ),
        elevation: 0,
      ),
      child: Text(status.actionLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
    );

    final messageRow = Row(
      children: [
        const Icon(
          Icons.location_off_outlined,
          size: 20,
          color: AppColors.accentCoral,
        ),
        const SizedBox(width: AppSpacing.gap),
        Expanded(
          child: Text(
            status.message,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              height: 1.3,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );

    return Semantics(
      container: true,
      liveRegion: true,
      label: '${status.message}. ${status.actionLabel}',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.gap),
        decoration: BoxDecoration(
          color: AppColors.accentCoralBg,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          border: Border.all(color: AppColors.accentCoral, width: 1),
        ),
        child: isLargeText
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  messageRow,
                  const SizedBox(height: AppSpacing.sm),
                  Align(
                    alignment: Alignment.centerRight,
                    child: actionButton,
                  ),
                ],
              )
            : Row(
                children: [
                  Expanded(child: messageRow),
                  const SizedBox(width: AppSpacing.sm),
                  actionButton,
                ],
              ),
      ),
    );
  }
}
