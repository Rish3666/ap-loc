import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/bw_theme.dart';

/// Reusable **PinHere** door mark driven by a single `progress` (`0` closed → `1` open).
///
/// Serves the splash, onboarding/profile header, and anywhere the logo appears.
/// Rounded-rectangle door frame (scaled `2px` stroke), left-hinged door panel
/// that narrows in perspective with `progress`, and a small round handle dot.
class DoorMark extends StatelessWidget {
  const DoorMark({
    super.key,
    this.size = 48,
    this.progress = 0.0,
    this.color,
  });

  /// Logical height of the door mark (width scales at `0.78` aspect ratio).
  final double size;

  /// `0.0` = closed, `1.0` = swung open (~`-75°`).
  final double progress;

  /// Optional ink override (defaults to `context.bw.fg`).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? context.bw.fg;
    final clamped = progress.clamp(0.0, 1.0);
    return SizedBox(
      width: size * 0.78,
      height: size,
      child: CustomPaint(
        painter: _DoorMarkPainter(progress: clamped, color: ink),
      ),
    );
  }
}

class _DoorMarkPainter extends CustomPainter {
  const _DoorMarkPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = (size.height * 0.042).clamp(1.5, 4.0);
    final radius = size.width * 0.16;

    final frameRect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final frameRRect = RRect.fromRectAndRadius(
      frameRect,
      Radius.circular(radius),
    );

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeJoin = StrokeJoin.round;

    canvas.drawRRect(frameRRect, strokePaint);

    // Door panel hinged on the left edge.
    final inset = stroke * 1.4;
    final innerLeft = frameRect.left + inset;
    final innerTop = frameRect.top + inset;
    final innerWidth = frameRect.width - inset * 2;
    final innerHeight = frameRect.height - inset * 2;

    final angle = progress * (75 * math.pi / 180);
    final panelWidth = innerWidth * math.cos(angle);
    final skew = innerHeight * 0.14 * math.sin(angle);

    final panel = Path()
      ..moveTo(innerLeft, innerTop)
      ..lineTo(innerLeft + panelWidth, innerTop + skew)
      ..lineTo(innerLeft + panelWidth, innerTop + innerHeight - skew)
      ..lineTo(innerLeft, innerTop + innerHeight)
      ..close();

    canvas.drawPath(
      panel,
      Paint()
        ..color = color.withValues(alpha: 0.12 + 0.08 * progress)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(panel, strokePaint..strokeWidth = stroke * 0.8);

    // Handle dot moves with the panel near the free right edge.
    final handleX = innerLeft + panelWidth * 0.78;
    final handleY = innerTop + innerHeight * 0.52;
    canvas.drawCircle(
      Offset(handleX, handleY),
      (stroke * 1.15).clamp(1.8, 4.5),
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _DoorMarkPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
