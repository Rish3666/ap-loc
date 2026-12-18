import 'package:material_ui/material_ui.dart';

import '../models/wifi_scan_record.dart';
import '../theme/app_theme.dart';

/// Single row in the recent Wi-Fi scan preview list.
///
/// Designed for `ListView.builder(itemExtent: 56)` at default text scales while
/// remaining overflow-free at large accessibility font scales.
class ApListTile extends StatelessWidget {
  const ApListTile({super.key, required this.record});

  final WifiScanRecord record;

  @override
  Widget build(BuildContext context) {
    final ssid = record.displaySsid;
    final rssiColor = signalColor(record.rssiDbm);
    final isLargeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;

    final bandChip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: AppColors.borderHairline,
          width: 1,
        ),
      ),
      child: Text(
        record.bandLabel,
        maxLines: 1,
        style: monoStyle(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: AppColors.textSecondary,
        ),
      ),
    );

    final rssiText = Text(
      '${record.rssiDbm} dBm',
      maxLines: 1,
      textAlign: TextAlign.right,
      style: monoStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: rssiColor,
      ),
    );

    return Semantics(
      container: true,
      label:
          '$ssid, ${record.bandLabel}, ${record.rssiDbm} dBm, ${record.bssid}',
      child: Material(
        color: AppColors.surface,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.listItemExtent,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: AppColors.borderHairline, width: 1),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ssid,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w400,
                        height: 1.25,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      record.bssid,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: monoStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              if (isLargeText)
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    bandChip,
                    const SizedBox(height: AppSpacing.xs),
                    rssiText,
                  ],
                )
              else ...[
                bandChip,
                const SizedBox(width: AppSpacing.sm),
                rssiText,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
