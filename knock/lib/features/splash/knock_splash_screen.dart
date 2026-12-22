import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Quick, minimal cold-start launch overlay for **PinHere** (~`620 ms`).
///
/// Renders [destination] underneath inside an [IgnorePointer] until exit starts.
/// Choreography (GPU-composited `Transform` + `Opacity` only):
/// - `0–300 ms`: anchored pin drops gently (`-14 -> 0`, scale `0.92 -> 1.0`),
///   one thin `#2ECC71` ring ripple expands from behind the pin base ring, and
///   the emerald inner dot pulses subtly (`0.55 -> 1.0`).
/// - `120–340 ms`: crisp white `PinHere` wordmark (wrapped in transparent
///   [Material] + `TextDecoration.none` to prevent yellow double underlines)
///   slides up (`8 -> 0`) and fades in.
/// - `420–620 ms`: overlay fades out (`1.0 -> 0.0`) with subtle forward zoom
///   (`1.0 -> 1.04`) while [destination] settles (`translateY 10 -> 0`,
///   `opacity 0 -> 1`), then unmounts cleanly.
///
/// Tap anywhere to skip. Respects `MediaQuery.disableAnimations`.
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
  static const int _fullMs = 620;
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

  double _interval(double t, double start, double end, [Curve curve = Curves.linear]) {
    if (t <= start) return 0.0;
    if (t >= end) return 1.0;
    return curve.transform(((t - start) / (end - start)).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    if (_removed) {
      return widget.destination;
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final t = _controller.value;
            // Subtle destination settle as the overlay exits (420–620 ms).
            final exitT = _interval(t, 0.677, 1.0, Curves.easeOutCubic);
            final exiting = t >= 0.677;
            return IgnorePointer(
              ignoring: !exiting,
              child: Opacity(
                opacity: t < 0.677 ? 1.0 : (0.0 + exitT).clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, 10.0 * (1.0 - exitT)),
                  child: child,
                ),
              ),
            );
          },
          child: widget.destination,
        ),
        AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.value;
            final exiting = t >= 0.677;
            final pinT = _interval(t, 0.0, 0.484, Curves.easeOutCubic);
            final wordT = _interval(t, 0.194, 0.548, Curves.easeOutCubic);
            final exitT = _interval(t, 0.677, 1.0, Curves.easeInOutCubic);

            final overlayAlpha = (1.0 - exitT).clamp(0.0, 1.0);
            final overlayScale = 1.0 + 0.04 * exitT;

            final pinDropY = -14.0 * (1.0 - pinT);
            final pinScale = 0.92 + 0.08 * pinT;
            final dotOpacity = 0.55 + 0.45 * pinT;

            final rippleScale = 0.8 + 0.95 * pinT;
            final rippleOpacity = 0.65 * (1.0 - pinT);

            final wordY = 8.0 * (1.0 - wordT);

            return IgnorePointer(
              ignoring: exiting,
              child: GestureDetector(
                key: const ValueKey<String>('knock_splash_overlay'),
                behavior: HitTestBehavior.opaque,
                onTap: _skipNow,
                child: AnimatedOpacity(
                  opacity: _skipOpacity,
                  duration: const Duration(milliseconds: 140),
                  child: RepaintBoundary(
                    child: Material(
                      type: MaterialType.transparency,
                      child: Opacity(
                        opacity: overlayAlpha,
                        child: Transform.scale(
                          scale: overlayScale,
                          child: ColoredBox(
                            color: BwColors.black,
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 112,
                                    height: 84,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      clipBehavior: Clip.none,
                                      children: [
                                        // One crisp thin emerald anchor ripple expanding behind pin base.
                                        Positioned(
                                          bottom: 8,
                                          child: Opacity(
                                            opacity: rippleOpacity.clamp(0.0, 1.0),
                                            child: Transform.scale(
                                              scale: rippleScale,
                                              child: Container(
                                                width: 56,
                                                height: 20,
                                                decoration: BoxDecoration(
                                                  borderRadius: BorderRadius.circular(999),
                                                  border: Border.all(
                                                    color: KnockAccents.freeGreen,
                                                    width: 1.5,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        Transform.translate(
                                          offset: Offset(0, pinDropY),
                                          child: Transform.scale(
                                            scale: pinScale,
                                            child: Opacity(
                                              opacity: pinT.clamp(0.0, 1.0),
                                              child: PinHereMark(
                                                size: 64,
                                                color: BwColors.white,
                                                dotColor: KnockAccents.freeGreen
                                                    .withValues(alpha: dotOpacity),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Transform.translate(
                                    offset: Offset(0, wordY),
                                    child: Opacity(
                                      opacity: wordT.clamp(0.0, 1.0),
                                      child: const Text(
                                        KnockBrand.appName,
                                        style: TextStyle(
                                          color: BwColors.white,
                                          fontSize: 32,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: -0.3,
                                          decoration: TextDecoration.none,
                                          decorationColor: Colors.transparent,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
