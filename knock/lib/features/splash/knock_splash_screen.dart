import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Quick, minimal cold-start launch overlay for **PinHere** (~`0.7 s`).
///
/// Renders [destination] underneath inside an [IgnorePointer] so it is warm and
/// ready on frame 1. Shows the matching [PinHereMark] + `PinHere` wordmark with
/// a crisp fade + subtle scale (`0.94 -> 1.0`), then fades smoothly away.
///
/// Tap anywhere to skip immediately. Respects `MediaQuery.disableAnimations`.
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
  static const int _fullMs = 700;
  static const int _reducedMs = 900;

  late final AnimationController _controller;
  late bool _removed = widget.skip;
  bool _started = false;
  bool _skipping = false;
  double _skipOpacity = 1.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _fullMs),
    )..addStatusListener(_handleStatus);

    if (widget.skip) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onFinished?.call();
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _startIfNeeded());
    }
  }

  void _startIfNeeded() {
    if (!mounted || _removed || _started) return;
    _started = true;
    final reduced = MediaQuery.disableAnimationsOf(context);
    _controller.duration = Duration(milliseconds: reduced ? _reducedMs : _fullMs);
    _controller.forward(from: 0.0);
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_removed && mounted) {
      setState(() => _removed = true);
      widget.onFinished?.call();
    }
  }

  void _skipNow() {
    if (_removed || _skipping) return;
    _skipping = true;
    _controller.stop();
    setState(() => _skipOpacity = 0.0);
    Future<void>.delayed(const Duration(milliseconds: 140), () {
      if (!mounted || _removed) return;
      setState(() => _removed = true);
      widget.onFinished?.call();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_removed) {
      return widget.destination;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? BwColors.black : BwColors.white;
    final fg = isDark ? BwColors.white : BwColors.black;

    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(child: widget.destination),
        GestureDetector(
          key: const ValueKey<String>('knock_splash_overlay'),
          behavior: HitTestBehavior.opaque,
          onTap: _skipNow,
          child: AnimatedOpacity(
            opacity: _skipOpacity,
            duration: const Duration(milliseconds: 140),
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                final t = _controller.value;
                // 0.00–0.32: fade & scale in, 0.32–0.70: brief hold, 0.70–1.00: fade out.
                final double overlayAlpha;
                if (t < 0.70) {
                  overlayAlpha = 1.0;
                } else {
                  overlayAlpha = (1.0 - (t - 0.70) / 0.30).clamp(0.0, 1.0);
                }
                final double markIn = (t / 0.32).clamp(0.0, 1.0);
                final double easedIn = Curves.easeOutCubic.transform(markIn);
                final double scale = 0.94 + 0.06 * easedIn;

                return ColoredBox(
                  color: bg.withValues(alpha: overlayAlpha),
                  child: Center(
                    child: Opacity(
                      opacity: (easedIn * overlayAlpha).clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: scale,
                        child: child,
                      ),
                    ),
                  ),
                );
              },
              child: RepaintBoundary(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PinHereMark(
                      size: 64,
                      color: fg,
                      dotColor: KnockAccents.freeGreen,
                    ),
                    const SizedBox(height: BwSpace.m),
                    Text(
                      KnockBrand.appName,
                      style: BwType.wordmark(fg, size: 36, spacing: 1.5),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
