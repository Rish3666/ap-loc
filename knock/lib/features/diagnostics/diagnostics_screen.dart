import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

const int _maxDisplayedScans = 10;

/// Monochrome technical scan log displaying up to the last 10 Wi-Fi scans.
class DiagnosticsScreen extends ConsumerWidget {
  const DiagnosticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<ScanResult>> scansAsync = ref.watch(
      recentScansProvider,
    );
    final DateTime now = ref.watch(clockProvider)();

    void refresh() => ref.invalidate(recentScansProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Diagnostics')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: BwSpace.maxContentWidth,
            ),
            child: scansAsync.isLoading
                ? const _DiagnosticsSkeletonList()
                : scansAsync.when(
                    loading: () => const _DiagnosticsSkeletonList(),
                    error: (_, _) => _DiagnosticsStateContainer(
                      child: EmptyState(
                        title: 'Could not load scans',
                        message:
                            'The recent Wi-Fi scan log could not be read. '
                            'Try again in a moment.',
                        actionLabel: 'Retry',
                        onAction: refresh,
                      ),
                    ),
                    data: (List<ScanResult> scans) {
                      if (scans.isEmpty) {
                        return _DiagnosticsStateContainer(
                          child: EmptyState(
                            title: 'No scans yet',
                            message:
                                'Scans will appear here once you turn on '
                                'location sharing.',
                            actionLabel: 'Refresh',
                            onAction: refresh,
                          ),
                        );
                      }

                      final List<ScanResult> sortedScans =
                          List<ScanResult>.from(scans)..sort(
                            (ScanResult a, ScanResult b) =>
                                b.timestamp.compareTo(a.timestamp),
                          );
                      final List<ScanResult> visibleScans = sortedScans
                          .take(_maxDisplayedScans)
                          .toList(growable: false);

                      return ListView.separated(
                        padding: const EdgeInsets.all(BwSpace.m),
                        itemCount: visibleScans.length + 1,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: BwSpace.s),
                        itemBuilder: (BuildContext context, int index) {
                          if (index == 0) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: BwSpace.s),
                              child: _DiagnosticsHeaderCard(
                                onRefresh: refresh,
                                isOffline: false,
                              ),
                            );
                          }
                          final ScanResult scan = visibleScans[index - 1];
                          return _ScanLogRow(scan: scan, now: now);
                        },
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }
}

class _DiagnosticsStateContainer extends StatelessWidget {
  const _DiagnosticsStateContainer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(BwSpace.m),
      child: child,
    );
  }
}

class _DiagnosticsHeaderCard extends StatelessWidget {
  const _DiagnosticsHeaderCard({
    required this.onRefresh,
    required this.isOffline,
  });

  final VoidCallback onRefresh;
  final bool isOffline;

  @override
  Widget build(BuildContext context) {
    final BwPalette p = context.bw;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(BwSpace.m),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BwRadius.cardBorder,
        border: Border.all(color: p.border, width: BwBorder.width),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              'Technical scan log (last 10)',
              style: BwType.leadStrong(p.fg),
            ),
          ),
          const SizedBox(height: BwSpace.xxs),
          Text(
            'Shows the strongest AP per scan for troubleshooting. '
            'Not shown to students.',
            style: BwType.caption(p.fgMuted),
          ),
          if (isOffline) ...[
            const SizedBox(height: BwSpace.s),
            Row(
              children: [
                const ExcludeSemantics(
                  child: StatusDot(kind: StatusKind.stale),
                ),
                const SizedBox(width: BwSpace.s),
                Expanded(
                  child: Text(
                    'Offline — showing cached scan log.',
                    style: BwType.caption(p.fgSecondary),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: BwSpace.m),
          IntrinsicWidth(
            child: BwButton(
              label: 'Refresh',
              variant: BwButtonVariant.secondary,
              expand: false,
              semanticsLabel: 'Refresh scan log',
              onPressed: onRefresh,
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanLogRow extends StatelessWidget {
  const _ScanLogRow({
    required this.scan,
    required this.now,
  });

  final ScanResult scan;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final BwPalette p = context.bw;
    final bool stale = isStale(scan.timestamp, now: now);
    final StatusKind statusKind = stale ? StatusKind.stale : StatusKind.live;
    final String statusLabel = stale ? 'Stale' : 'Live';
    final String relativeTime = formatLastSeen(scan.timestamp, now: now);
    final String clockTime = formatTimeOfDay(
      scan.timestamp.hour,
      scan.timestamp.minute,
    );
    final String apCountLabel =
        '${scan.aps.length} ${scan.aps.length == 1 ? 'AP' : 'APs'}';
    final ScannedAp? topAp = scan.topAp;

    final String semanticsSummary = topAp != null
        ? '$statusLabel scan, $relativeTime at $clockTime, $apCountLabel, '
              'top AP BSSID ${topAp.bssid}, RSSI ${topAp.rssi} dBm, '
              'band ${topAp.bandLabel}'
        : '$statusLabel scan, $relativeTime at $clockTime, $apCountLabel, '
              'no access points recorded';

    return Semantics(
      container: true,
      label: semanticsSummary,
      child: ExcludeSemantics(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(BwSpace.cardPad),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BwRadius.tileBorder,
            border: Border.all(color: p.border, width: BwBorder.width),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: BwSpace.s,
                runSpacing: BwSpace.xxs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      StatusDot(kind: statusKind, label: statusLabel),
                      const SizedBox(width: BwSpace.xxs),
                      Text(
                        statusLabel,
                        style: BwType.captionStrong(p.fgSecondary),
                      ),
                    ],
                  ),
                  Text(
                    '$relativeTime · $clockTime',
                    style: BwType.bodyStrong(p.fg),
                  ),
                  Text(
                    apCountLabel,
                    style: BwType.caption(p.fgMuted),
                  ),
                ],
              ),
              const SizedBox(height: BwSpace.s),
              const Divider(),
              const SizedBox(height: BwSpace.s),
              if (topAp != null)
                Wrap(
                  spacing: BwSpace.m,
                  runSpacing: BwSpace.s,
                  children: [
                    _ScanMetric(label: 'BSSID', value: topAp.bssid),
                    _ScanMetric(label: 'RSSI', value: '${topAp.rssi} dBm'),
                    _ScanMetric(label: 'Band', value: topAp.bandLabel),
                  ],
                )
              else
                Text(
                  'No access points recorded.',
                  style: BwType.body(p.fgMuted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScanMetric extends StatelessWidget {
  const _ScanMetric({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final BwPalette p = context.bw;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: BwType.caption(p.fgMuted)),
        Text(value, style: BwType.bodyStrong(p.fg)),
      ],
    );
  }
}

class _DiagnosticsSkeletonList extends StatelessWidget {
  const _DiagnosticsSkeletonList();

  @override
  Widget build(BuildContext context) {
    final BwPalette p = context.bw;

    return Semantics(
      container: true,
      label: 'Loading recent scans',
      child: ExcludeSemantics(
        child: ListView(
          padding: const EdgeInsets.all(BwSpace.m),
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(BwSpace.m),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BwRadius.cardBorder,
                border: Border.all(color: p.border, width: BwBorder.width),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FractionallySizedBox(
                    widthFactor: 0.65,
                    alignment: Alignment.centerLeft,
                    child: Skeleton(height: BwSpace.m),
                  ),
                  SizedBox(height: BwSpace.s),
                  Skeleton(height: BwSpace.s),
                  SizedBox(height: BwSpace.m),
                  Skeleton(height: BwSpace.touchMin),
                ],
              ),
            ),
            const SizedBox(height: BwSpace.m),
            const _ScanRowSkeleton(),
            const SizedBox(height: BwSpace.s),
            const _ScanRowSkeleton(),
            const SizedBox(height: BwSpace.s),
            const _ScanRowSkeleton(),
            const SizedBox(height: BwSpace.s),
            const _ScanRowSkeleton(),
            const SizedBox(height: BwSpace.s),
            const _ScanRowSkeleton(),
          ],
        ),
      ),
    );
  }
}

class _ScanRowSkeleton extends StatelessWidget {
  const _ScanRowSkeleton();

  @override
  Widget build(BuildContext context) {
    final BwPalette p = context.bw;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(BwSpace.cardPad),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BwRadius.tileBorder,
        border: Border.all(color: p.border, width: BwBorder.width),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(flex: 3, child: Skeleton(height: BwSpace.m)),
              SizedBox(width: BwSpace.m),
              Expanded(child: Skeleton(height: BwSpace.s)),
            ],
          ),
          SizedBox(height: BwSpace.s),
          FractionallySizedBox(
            widthFactor: 0.75,
            alignment: Alignment.centerLeft,
            child: Skeleton(height: BwSpace.m),
          ),
        ],
      ),
    );
  }
}
