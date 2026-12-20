import 'dart:math' as math;
import 'dart:ui' show PathMetric, lerpDouble;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Smooth cold-start (and on-demand replay) door-opening splash overlay for **KNOCK**.
///
/// Renders [destination] underneath inside an [IgnorePointer] so it is warm and
/// ready on frame 1. One [AnimationController] (`2.8 s`, started post-frame):
/// - `0.00–0.50 s`: closed door draws in seamlessly from Android splash; `KNOCK` fades in.
/// - `0.35–1.45 s`: `"Find the right door."` fades & rises word-by-word (`140 ms`
///   stagger, `380 ms` each, last word brighter).
/// - `1.45–1.75 s`: hold, door closed, everything readable.
/// - `1.75–2.35 s`: panel swings open on left hinge (`rotateY` `0 → -75°`,
///   `Matrix4` perspective) + warm-white-to-teal glow + one light haptic.
/// - `2.35–2.80 s`: push through doorway (scale `1 → 14`, expanding rounded-rect
///   hole revealing [destination]), then remove overlay and enable touch.
///
/// With `MediaQuery.disableAnimations == true`, shows a calm static version:
/// fade in (`300 ms`), hold (`700 ms`), fade out (`250 ms`).
class SplashDoor extends StatefulWidget {
  const SplashDoor({
    super.key,
    required this.destination,
    this.skip = false,
    this.onFinished,
  });

  final Widget destination;
  final bool skip;
  final VoidCallback? onFinished;

  @override
  State<SplashDoor> createState() => _SplashDoorState();
}

class _SplashDoorState extends State<SplashDoor>
    with SingleTickerProviderStateMixin {
  static const int _fullMs = 2800;
  static const int _reducedMs = 1250; // 300 in + 700 hold + 250 out

  late final AnimationController _controller;
  late bool _removed = widget.skip;
  bool _started = false;
  bool _reducedMotion = false;
  bool _hapticFired = false;
  bool _skipping = false;
  double _skipOpacity = 1.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _fullMs),
    )
      ..addListener(_handleTick)
      ..addStatusListener(_handleStatus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started || _removed) return;
    _started = true;
    _reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (_reducedMotion) {
      _controller.duration = const Duration(milliseconds: _reducedMs);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _removed || _skipping) return;
      _controller.forward();
    });
  }

  void _handleTick() {
    if (!_reducedMotion && !_hapticFired && _controller.value >= (1750 / _fullMs)) {
      _hapticFired = true;
      HapticFeedback.lightImpact();
    }
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted && !_removed) {
      setState(() => _removed = true);
      widget.onFinished?.call();
    }
  }

  void _skipNow() {
    if (_skipping || _removed) return;
    _skipping = true;
    _controller.stop();
    setState(() => _skipOpacity = 0.0);
    Future<void>.delayed(const Duration(milliseconds: 150), () {
      if (mounted && !_removed) {
        setState(() => _removed = true);
        widget.onFinished?.call();
      }
    });
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_handleTick)
      ..removeStatusListener(_handleStatus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_removed) {
      return widget.destination;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          ignoring: true,
          child: widget.destination,
        ),
        GestureDetector(
          key: const Key('knock_splash_overlay'),
          behavior: HitTestBehavior.opaque,
          onTap: _skipNow,
          child: AnimatedOpacity(
            opacity: _skipOpacity,
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _SplashDoorPainter(
                  animation: _controller,
                  reducedMotion: _reducedMotion,
                  isDark: isDark,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SplashDoorPainter extends CustomPainter {
  _SplashDoorPainter({
    required this.animation,
    required this.reducedMotion,
    required this.isDark,
  }) : super(repaint: animation) {
    _framePath = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: _doorW, height: _doorH),
          const Radius.circular(_doorRadius),
        ),
      );
    _frameMetrics = _framePath.computeMetrics().toList(growable: false);
    _wordmarkPainter = TextPainter(
      text: TextSpan(
        text: KnockBrand.appName,
        style: BwType.wordmark(BwColors.white, size: 36, spacing: 2.0),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  final Animation<double> animation;
  final bool reducedMotion;
  final bool isDark;

  static const double _totalMs = 2800.0;
  static const double _doorW = 84.0;
  static const double _doorH = 108.0;
  static const double _doorRadius = 18.0;
  static const List<String> _words = <String>['Find', 'the', 'right', 'door.'];

  late final Path _framePath;
  late final List<PathMetric> _frameMetrics;
  late final TextPainter _wordmarkPainter;

  final Paint _bgPaint = Paint()..style = PaintingStyle.fill;
  final Paint _framePaint = Paint()
    ..color = BwColors.white
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.6
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final Paint _panelFillPaint = Paint()..style = PaintingStyle.fill;
  final Paint _panelStrokePaint = Paint()
    ..color = BwColors.white
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8;
  final Paint _handlePaint = Paint()
    ..color = BwColors.white
    ..style = PaintingStyle.fill;
  final Paint _lightPaint = Paint()..style = PaintingStyle.fill;

  double _seg(double value, double begin, double end, [Curve curve = Curves.linear]) {
    if (value <= begin) return 0.0;
    if (value >= end) return 1.0;
    return curve.transform((value - begin) / (end - begin));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final bgColor = BwColors.black;

    if (reducedMotion) {
      // 300ms fade in, 700ms hold, 250ms fade out (1250ms total)
      final tMs = animation.value * 1250.0;
      final fadeIn = _seg(tMs, 0, 300, Curves.easeOut);
      final fadeOut = 1.0 - _seg(tMs, 1000, 1250, Curves.easeOut);
      final alpha = (fadeIn * fadeOut).clamp(0.0, 1.0);

      _bgPaint.color = bgColor.withValues(alpha: fadeOut);
      canvas.drawRect(Offset.zero & size, _bgPaint);

      if (alpha > 0.01) {
        _drawClosedDoor(canvas, center, alpha, 1.0);
        _drawWordmark(canvas, center, alpha);
        _drawTaglineReduced(canvas, center, alpha);
      }
      return;
    }

    final tMs = animation.value * _totalMs;
    final drawT = _seg(tMs, 0, 500, Curves.easeOutCubic);
    final wordmarkIn = _seg(tMs, 0, 500, Curves.easeOutCubic);
    final swingT = _seg(tMs, 1750, 2350, Curves.easeInOutCubic);
    final pushT = _seg(tMs, 2350, 2800, Curves.easeInOutCubic);
    final textOut = 1.0 - _seg(tMs, 2250, 2520, Curves.easeOut);
    final tailFade = 1.0 - _seg(tMs, 2600, 2800, Curves.easeOut);

    final scale = lerpDouble(1.0, 14.0, pushT)!;
    final holeW = _doorW * scale * (0.90 + 0.10 * pushT);
    final holeH = _doorH * scale * (0.90 + 0.10 * pushT);
    final holeRadius = lerpDouble(_doorRadius, 0, pushT)!.clamp(0.0, 120.0);
    final holeRect = Rect.fromCenter(center: center, width: holeW, height: holeH);
    final fullRect = Offset.zero & size;

    // 1. Background overlay with expanding doorway cutout during push-through.
    if (pushT > 0.005) {
      final overlay = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(fullRect)
        ..addRRect(RRect.fromRectAndRadius(holeRect, Radius.circular(holeRadius)));
      _bgPaint.color = bgColor.withValues(alpha: tailFade);
      canvas.drawPath(overlay, _bgPaint);
    } else {
      _bgPaint.color = bgColor;
      canvas.drawRect(fullRect, _bgPaint);
    }

    // 2. Soft warm-white-to-faint-teal radial glow behind swinging door panel.
    if (swingT > 0 && pushT < 1.0) {
      final lightAlpha = (swingT * 0.62 * (1.0 - pushT)).clamp(0.0, 1.0);
      final lightRect = Rect.fromCenter(
        center: center,
        width: _doorW * scale * 1.15,
        height: _doorH * scale * 1.15,
      );
      _lightPaint.shader = RadialGradient(
        colors: [
          const Color(0xFFF6FBF9).withValues(alpha: lightAlpha),
          BwColors.auroraTeal.withValues(alpha: lightAlpha * 0.55),
          Colors.transparent,
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(lightRect);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: center,
            width: _doorW * scale * 0.92,
            height: _doorH * scale * 0.92,
          ),
          Radius.circular(holeRadius),
        ),
        _lightPaint,
      );
    }

    // 3. Door frame + swinging perspective panel + handle dot.
    final frameAlpha = (1.0 - _seg(tMs, 2480, 2780, Curves.easeOut)).clamp(0.0, 1.0);
    if (frameAlpha > 0.01) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(scale);

      // Keep frame faintly visible from t=0 so Android splash hands over smoothly.
      _framePaint.color = BwColors.white.withValues(alpha: frameAlpha * 0.25);
      canvas.drawPath(_framePath, _framePaint);

      _framePaint.color = BwColors.white.withValues(alpha: frameAlpha);
      if (drawT < 1.0) {
        for (final metric in _frameMetrics) {
          canvas.drawPath(
            metric.extractPath(0, metric.length * drawT),
            _framePaint,
          );
        }
      } else {
        canvas.drawPath(_framePath, _framePaint);
      }

      // Swinging left-hinged panel with perspective (0 to -75 degrees).
      final angle = -swingT * (75 * math.pi / 180);
      const inset = 8.0;
      const pLeft = -_doorW / 2 + inset;
      const pH = _doorH - inset * 2;
      const pW = _doorW - inset * 2;

      canvas.save();
      canvas.translate(pLeft, 0);
      final matrix = Matrix4.identity()
        ..setEntry(3, 2, 0.0012)
        ..rotateY(angle);
      canvas.transform(matrix.storage);

      final panelRRect = RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, -pH / 2, pW, pH),
        const Radius.circular(10),
      );
      _panelFillPaint.color = BwColors.white.withValues(alpha: 0.10 * frameAlpha);
      _panelStrokePaint.color = BwColors.white.withValues(alpha: frameAlpha);
      canvas.drawRRect(panelRRect, _panelFillPaint);
      canvas.drawRRect(panelRRect, _panelStrokePaint);

      _handlePaint.color = BwColors.white.withValues(alpha: frameAlpha);
      canvas.drawCircle(const Offset(pW * 0.78, 2), 3.4, _handlePaint);
      canvas.restore();

      canvas.restore();
    }

    // 4. Wordmark KNOCK (fades in 0–500 ms, fades out during push-through).
    final wmAlpha = (wordmarkIn * textOut).clamp(0.0, 1.0);
    if (wmAlpha > 0.01) {
      _drawWordmark(canvas, center, wmAlpha);
    }

    // 5. Word-by-word fade+rise tagline (0.35–1.45 s, last word brighter).
    if (tMs >= 350 && textOut > 0.01) {
      _drawTaglineAnimated(canvas, center, tMs, textOut);
    }
  }

  void _drawClosedDoor(Canvas canvas, Offset center, double alpha, double trim) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    _framePaint.color = BwColors.white.withValues(alpha: alpha);
    canvas.drawPath(_framePath, _framePaint);
    const inset = 8.0;
    const pLeft = -_doorW / 2 + inset;
    const pH = _doorH - inset * 2;
    const pW = _doorW - inset * 2;
    final panelRRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(pLeft, -pH / 2, pW, pH),
      const Radius.circular(10),
    );
    _panelFillPaint.color = BwColors.white.withValues(alpha: 0.10 * alpha);
    _panelStrokePaint.color = BwColors.white.withValues(alpha: alpha * trim);
    canvas.drawRRect(panelRRect, _panelFillPaint);
    canvas.drawRRect(panelRRect, _panelStrokePaint);
    _handlePaint.color = BwColors.white.withValues(alpha: alpha * trim);
    canvas.drawCircle(const Offset(pLeft + pW * 0.78, 2), 3.4, _handlePaint);
    canvas.restore();
  }

  void _drawWordmark(Canvas canvas, Offset center, double alpha) {
    final top = center.dy + _doorH / 2 + 28;
    final left = center.dx - _wordmarkPainter.width / 2;
    // Paint with alpha via Paint blend? TextSpan color changes alpha cleanly.
    final tp = TextPainter(
      text: TextSpan(
        text: KnockBrand.appName,
        style: BwType.wordmark(
          BwColors.white.withValues(alpha: alpha),
          size: 36,
          spacing: 2.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(left, top));
  }

  void _drawTaglineReduced(Canvas canvas, Offset center, double alpha) {
    final top = center.dy + _doorH / 2 + 28 + _wordmarkPainter.height + 10;
    final baseColor = isDark ? const Color(0xFF9A9A9A) : const Color(0xFF4A4A4A);
    final tp = TextPainter(
      text: TextSpan(
        text: KnockBrand.tagline,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w400,
          letterSpacing: 0.3,
          color: baseColor.withValues(alpha: alpha),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(center.dx - tp.width / 2, top));
  }

  void _drawTaglineAnimated(Canvas canvas, Offset center, double tMs, double textOut) {
    final top = center.dy + _doorH / 2 + 28 + _wordmarkPainter.height + 10;
    const baseHex = Color(0xFF9A9A9A);
    const doorBright = Color(0xFFDEDEDE);

    // Measure full line widths so words stay centered.
    final wordWidths = <double>[];
    final spaceWidth = 6.0;
    double totalWidth = 0;
    for (int i = 0; i < _words.length; i++) {
      final measure = TextPainter(
        text: TextSpan(
          text: _words[i],
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w400,
            letterSpacing: 0.3,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      wordWidths.add(measure.width);
      totalWidth += measure.width + (i < _words.length - 1 ? spaceWidth : 0);
    }

    double cursorX = center.dx - totalWidth / 2;
    for (int i = 0; i < _words.length; i++) {
      final start = 350.0 + i * 140.0;
      final end = start + 380.0;
      final wt = _seg(tMs, start, end, Curves.easeOutCubic);
      final alpha = (wt * textOut).clamp(0.0, 1.0);
      final dy = 10.0 * (1.0 - wt);
      final wordColor = (i == _words.length - 1 ? doorBright : baseHex)
          .withValues(alpha: alpha);

      if (alpha > 0.01) {
        final tp = TextPainter(
          text: TextSpan(
            text: _words[i],
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w400,
              letterSpacing: 0.3,
              color: wordColor,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(cursorX, top + dy));
      }
      cursorX += wordWidths[i] + spaceWidth;
    }
  }

  @override
  bool shouldRepaint(covariant _SplashDoorPainter oldDelegate) =>
      oldDelegate.reducedMotion != reducedMotion || oldDelegate.isDark != isDark;
}
