import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../theme/bw_theme.dart';

/// Static, cheap aurora backdrop painted behind every **PinHere** screen.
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

/// Inline minimalist mark matching the **PinHere** adaptive launcher icon:
/// drop-pin anchored onto a horizontal target ring with an optional emerald live dot.
class PinHereMark extends StatelessWidget {
  const PinHereMark({
    super.key,
    this.size = 24,
    this.color,
    this.dotColor,
  });

  final double size;
  final Color? color;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? context.bw.fg;
    final beacon = dotColor ?? KnockAccents.freeGreen;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _PinHereMarkPainter(color: ink, dotColor: beacon),
      ),
    );
  }
}

class _PinHereMarkPainter extends CustomPainter {
  const _PinHereMarkPainter({required this.color, required this.dotColor});

  final Color color;
  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Horizontal anchor target ring under the pin tip.
    final ringPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.08).clamp(1.2, 3.0)
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.80),
        width: w * 0.62,
        height: h * 0.22,
      ),
      ringPaint,
    );

    // Drop-pin body with hollow inner cutout (evenOdd fill).
    final cx = w * 0.5;
    final cy = h * 0.37;
    final pinPath = Path()
      ..fillType = PathFillType.evenOdd
      ..moveTo(cx, h * 0.09)
      ..cubicTo(w * 0.30, h * 0.09, w * 0.19, h * 0.22, w * 0.19, h * 0.39)
      ..cubicTo(w * 0.19, h * 0.58, w * 0.44, h * 0.76, cx, h * 0.80)
      ..cubicTo(w * 0.56, h * 0.76, w * 0.81, h * 0.58, w * 0.81, h * 0.39)
      ..cubicTo(w * 0.81, h * 0.22, w * 0.70, h * 0.09, cx, h * 0.09)
      ..close()
      ..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: w * 0.145));

    canvas.drawPath(
      pinPath,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );

    // Center live beacon dot inside the pin.
    canvas.drawCircle(
      Offset(cx, cy),
      math.max(1.4, w * 0.075),
      Paint()
        ..color = dotColor
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _PinHereMarkPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.dotColor != dotColor;
}

/// Opacity-only pulsing status dot (`0.45 -> 1.0`, `1200ms` reverse) strictly on the dot.
class _PulsingStatusDot extends StatefulWidget {
  const _PulsingStatusDot({
    required this.isLive,
    required this.liveColor,
    required this.idleColor,
  });

  final bool isLive;
  final Color liveColor;
  final Color idleColor;

  @override
  State<_PulsingStatusDot> createState() => _PulsingStatusDotState();
}

class _PulsingStatusDotState extends State<_PulsingStatusDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _opacity = Tween<double>(begin: 0.45, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    if (widget.isLive) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant _PulsingStatusDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isLive && !oldWidget.isLive) {
      _controller.repeat(reverse: true);
    } else if (!widget.isLive && oldWidget.isLive) {
      _controller.stop();
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final dot = Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: widget.isLive ? widget.liveColor : Colors.transparent,
        border: widget.isLive
            ? null
            : Border.all(color: widget.idleColor, width: 1.5),
      ),
    );

    if (!widget.isLive || reduceMotion) {
      return dot;
    }
    return RepaintBoundary(
      child: FadeTransition(
        opacity: _opacity,
        child: dot,
      ),
    );
  }
}

/// Shared tab header: centered `PinHere` (`w900`) with matching inline pin mark,
/// quick `220ms` fade + scale entrance on first launch, round `44px` theme cycler,
/// and compact status pill (`● Sharing` / `○ Off` / `○ Paused`).
class KnockHeader extends StatefulWidget {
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

  @override
  State<KnockHeader> createState() => _KnockHeaderState();
}

class _KnockHeaderState extends State<KnockHeader> {
  bool _entered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() => _entered = true);
      }
    });
  }

  IconData _iconFor(AppThemeMode mode) => switch (mode) {
    AppThemeMode.oledDark => Icons.dark_mode_rounded,
    AppThemeMode.morning => Icons.light_mode_rounded,
    AppThemeMode.system => Icons.brightness_auto_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final swapDuration = BwMotion.resolve(context, BwMotion.control);
    final enterDuration = BwMotion.resolve(
      context,
      const Duration(milliseconds: 220),
    );

    return Column(
      children: [
        SizedBox(
          height: 48,
          child: Row(
            children: [
              const SizedBox(width: 44),
              Expanded(
                child: Center(
                  child: AnimatedOpacity(
                    opacity: _entered ? 1.0 : 0.0,
                    duration: enterDuration,
                    curve: BwMotion.curve,
                    child: AnimatedScale(
                      scale: _entered ? 1.0 : 0.96,
                      duration: enterDuration,
                      curve: BwMotion.curve,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PinHereMark(
                              size: 24,
                              color: p.fg,
                              dotColor: widget.isLive
                                  ? KnockAccents.freeGreen
                                  : p.fgMuted,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              KnockBrand.appName,
                              style: BwType.wordmark(
                                p.fg,
                                size: 32,
                                spacing: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: 'Switch theme. Current: ${widget.themeMode.label}',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onCycleTheme,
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
                        _iconFor(widget.themeMode),
                        key: ValueKey<AppThemeMode>(widget.themeMode),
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
              _PulsingStatusDot(
                isLive: widget.isLive,
                liveColor: p.accentGreen,
                idleColor: p.fgMuted,
              ),
              const SizedBox(width: BwSpace.s),
              Text(
                widget.statusText,
                style: BwType.captionStrong(p.fg),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
