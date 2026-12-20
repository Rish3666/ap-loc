import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../theme/bw_theme.dart';

/// Static, cheap aurora backdrop painted behind every **KNOCK** screen.
///
/// - **OLED Dark:** pure `#000000` with two faint radial gradients (teal top-left,
///   deep blue bottom-right).
/// - **Morning:** soft vertical gradient of sky, sand, and sage.
class AuroraBackground extends StatelessWidget {
  const AuroraBackground({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;

    return DecoratedBox(
      decoration: p.isDark
          ? BoxDecoration(color: p.bg)
          : BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [p.morningTop, p.morningMid, p.morningBottom],
              ),
            ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (p.isDark) ...[
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-0.85, -0.85),
                    radius: 1.15,
                    colors: [p.auroraTopLeft, Colors.transparent],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.9, 0.9),
                    radius: 1.1,
                    colors: [p.auroraBottomRight, Colors.transparent],
                  ),
                ),
              ),
            ),
          ],
          child,
        ],
      ),
    );
  }
}

/// Translucent glass card (no shadow, no per-card `BackdropFilter`).
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.radius = BwRadius.card,
    this.padding = const EdgeInsets.all(BwSpace.cardPad),
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: p.glassFill,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: p.glassBorder, width: BwBorder.width),
      ),
      child: child,
    );
  }
}

/// Small uppercase section label with `1.2` letter spacing.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(
        text.toUpperCase(),
        style: BwType.sectionLabel(context.bw.fgMuted),
      ),
    );
  }
}

/// Shared tab header: centered `KNOCK` (`w900`), round `44px` theme cycler,
/// and compact status pill (`● Sharing` / `○ Off` / `○ Paused`).
class KnockHeader extends StatelessWidget {
  const KnockHeader({
    super.key,
    required this.themeMode,
    required this.onCycleTheme,
    required this.statusText,
    required this.isLive,
  });

  final AppThemeMode themeMode;
  final VoidCallback onCycleTheme;
  final String statusText;
  final bool isLive;

  IconData _iconFor(AppThemeMode mode) => switch (mode) {
    AppThemeMode.oledDark => Icons.dark_mode_rounded,
    AppThemeMode.morning => Icons.light_mode_rounded,
    AppThemeMode.system => Icons.brightness_auto_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final swapDuration = BwMotion.resolve(context, BwMotion.control);

    return Column(
      children: [
        SizedBox(
          height: 48,
          child: Row(
            children: [
              const SizedBox(width: 44),
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      KnockBrand.appName,
                      style: BwType.wordmark(p.fg, size: 34, spacing: 1.5),
                    ),
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: 'Switch theme. Current: ${themeMode.label}',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onCycleTheme,
                  child: Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p.glassFill,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: p.glassBorder,
                        width: BwBorder.width,
                      ),
                    ),
                    child: AnimatedSwitcher(
                      duration: swapDuration,
                      switchInCurve: BwMotion.curve,
                      switchOutCurve: BwMotion.curve,
                      child: Icon(
                        _iconFor(themeMode),
                        key: ValueKey<AppThemeMode>(themeMode),
                        size: 20,
                        color: p.fg,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: BwSpace.s),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: BwSpace.m,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: p.glassFill,
            borderRadius: BwRadius.pillBorder,
            border: Border.all(color: p.glassBorder, width: BwBorder.width),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isLive ? p.accentGreen : Colors.transparent,
                  border: isLive
                      ? null
                      : Border.all(color: p.fgMuted, width: 1.5),
                ),
              ),
              const SizedBox(width: BwSpace.s),
              Text(
                statusText,
                style: BwType.captionStrong(p.fg),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
