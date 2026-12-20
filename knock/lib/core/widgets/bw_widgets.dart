import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../theme/bw_theme.dart';

/// Press feedback wrapper using strictly `120ms` opacity transition (no ripple).
class _BwPressable extends StatefulWidget {
  const _BwPressable({
    required this.onTap,
    required this.child,
    this.enabled = true,
  });

  final VoidCallback? onTap;
  final Widget child;
  final bool enabled;

  @override
  State<_BwPressable> createState() => _BwPressableState();
}

class _BwPressableState extends State<_BwPressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && widget.onTap != null;
    final opacity = !active
        ? BwMotion.disabledOpacity
        : (_pressed ? BwMotion.pressedOpacity : 1.0);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: active ? (_) => _setPressed(true) : null,
      onTapUp: active ? (_) => _setPressed(false) : null,
      onTapCancel: active ? () => _setPressed(false) : null,
      onTap: active ? widget.onTap : null,
      child: AnimatedOpacity(
        duration: BwMotion.fast,
        opacity: opacity,
        child: widget.child,
      ),
    );
  }
}

enum BwButtonVariant { primary, secondary, destructive }

/// Monochrome pill button (`52px` height, `999` radius, `0` elevation).
class BwButton extends StatelessWidget {
  const BwButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = BwButtonVariant.primary,
    this.expand = true,
    this.semanticsLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final BwButtonVariant variant;
  final bool expand;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final enabled = onPressed != null;

    final Color bg;
    final Color fg;
    final Border? border;
    switch (variant) {
      case BwButtonVariant.primary:
        bg = p.inverseBg;
        fg = p.inverseFg;
        border = null;
      case BwButtonVariant.secondary:
        bg = p.secondaryBg;
        fg = p.fg;
        border = null;
      case BwButtonVariant.destructive:
        bg = p.secondaryBg;
        fg = p.fg;
        border = Border.all(color: p.border, width: BwBorder.width);
    }

    final box = Container(
      constraints: const BoxConstraints(
        minHeight: BwSpace.buttonHeight,
        minWidth: BwSpace.touchMin,
      ),
      width: expand ? double.infinity : null,
      padding: const EdgeInsets.symmetric(
        horizontal: BwSpace.l,
        vertical: BwSpace.s,
      ),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BwRadius.pillBorder,
        border: border,
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: BwType.leadStrong(fg),
      ),
    );

    final inner = expand ? box : IntrinsicWidth(child: box);

    return Semantics(
      button: true,
      enabled: enabled,
      excludeSemantics: true,
      label: semanticsLabel ?? label,
      onTap: enabled ? onPressed : null,
      child: _BwPressable(
        enabled: enabled,
        onTap: onPressed,
        child: inner,
      ),
    );
  }
}

/// Compact pill switch track used inside [BwToggle] and Home sharing tile.
class BwSwitchTrack extends StatelessWidget {
  const BwSwitchTrack({
    super.key,
    required this.value,
  });

  final bool value;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Container(
      width: 56,
      height: 32,
      padding: const EdgeInsets.all(BwSpace.xxs),
      decoration: BoxDecoration(
        color: value ? p.accentGreen : p.glassFill,
        borderRadius: BwRadius.pillBorder,
        border: value
            ? null
            : Border.all(color: p.glassBorder, width: BwBorder.width),
      ),
      child: AnimatedAlign(
        duration: BwMotion.resolve(context, BwMotion.control),
        curve: BwMotion.curve,
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: value ? BwColors.white : p.fgMuted,
            borderRadius: BwRadius.pillBorder,
          ),
        ),
      ),
    );
  }
}

/// Large accessible monochrome toggle with soft `24` radius card.
class BwToggle extends StatelessWidget {
  const BwToggle({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.subtitle,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String label;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final enabled = onChanged != null;
    final semanticLabel = subtitle != null ? '$label. $subtitle' : label;

    return Semantics(
      toggled: value,
      enabled: enabled,
      excludeSemantics: true,
      label: semanticLabel,
      onTap: enabled ? () => onChanged!(!value) : null,
      child: _BwPressable(
        enabled: enabled,
        onTap: enabled ? () => onChanged!(!value) : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: BwSpace.touchMin),
          padding: const EdgeInsets.all(BwSpace.cardPad),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BwRadius.cardBorder,
            border: Border.all(color: p.border, width: BwBorder.width),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: BwType.leadStrong(p.fg)),
                    if (subtitle != null) ...[
                      const SizedBox(height: BwSpace.xxs),
                      Text(subtitle!, style: BwType.caption(p.fgMuted)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: BwSpace.m),
              BwSwitchTrack(value: value),
            ],
          ),
        ),
      ),
    );
  }
}

/// Option item for [BwSegmented].
@immutable
class BwSegmentOption<T> {
  const BwSegmentOption({required this.value, required this.label});

  final T value;
  final String label;
}

/// Monochrome wrapping pill chips that never overflow at `1.3x` scale.
class BwSegmented<T> extends StatelessWidget {
  const BwSegmented({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.semanticsLabel,
  });

  final List<BwSegmentOption<T>> options;
  final T selected;
  final ValueChanged<T>? onChanged;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final enabled = onChanged != null;

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: semanticsLabel,
      child: Wrap(
        spacing: BwSpace.s,
        runSpacing: BwSpace.s,
        children: [
          for (final option in options)
            _SegmentTile(
              label: option.label,
              isSelected: option.value == selected,
              enabled: enabled,
              palette: p,
              onTap: enabled ? () => onChanged!(option.value) : null,
            ),
        ],
      ),
    );
  }
}

class _SegmentTile extends StatelessWidget {
  const _SegmentTile({
    required this.label,
    required this.isSelected,
    required this.enabled,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final bool enabled;
  final BwPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      enabled: enabled,
      excludeSemantics: true,
      label: label,
      onTap: onTap,
      child: _BwPressable(
        enabled: enabled,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: BwSpace.touchMin,
            minWidth: BwSpace.touchMin,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: BwSpace.m,
            vertical: BwSpace.s,
          ),
          decoration: BoxDecoration(
            color: isSelected ? palette.inverseBg : palette.secondaryBg,
            borderRadius: BwRadius.pillBorder,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                textAlign: TextAlign.center,
                style: isSelected
                    ? BwType.bodyStrong(palette.inverseFg)
                    : BwType.body(palette.fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Reusable `>= 48px` monochrome rounded tile row.
class BwRow extends StatelessWidget {
  const BwRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.bordered = true,
    this.semanticsLabel,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool bordered;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final content = Container(
      constraints: const BoxConstraints(minHeight: BwSpace.touchMin),
      padding: const EdgeInsets.symmetric(
        horizontal: BwSpace.cardPad,
        vertical: BwSpace.m,
      ),
      decoration: bordered
          ? BoxDecoration(
              color: p.surface,
              borderRadius: BwRadius.tileBorder,
              border: Border.all(color: p.border, width: BwBorder.width),
            )
          : null,
      child: Row(
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: BwSpace.s),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(title, style: BwType.bodyStrong(p.fg)),
                if (subtitle != null) ...[
                  const SizedBox(height: BwSpace.xxs),
                  Text(subtitle!, style: BwType.caption(p.fgMuted)),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: BwSpace.s),
            Flexible(flex: 0, child: trailing!),
          ],
        ],
      ),
    );

    final wrapped = Semantics(
      button: onTap != null,
      excludeSemantics: onTap != null && semanticsLabel != null,
      label: semanticsLabel ?? title,
      onTap: onTap,
      child: content,
    );

    if (onTap == null) return wrapped;
    return _BwPressable(onTap: onTap, child: wrapped);
  }
}

/// Shape-coded monochrome status dot (never uses color to convey state):
/// - `live`: filled dot
/// - `stale`: hollow dot
/// - `unavailable`: dashed circle outline
class StatusDot extends StatelessWidget {
  const StatusDot({
    super.key,
    required this.kind,
    this.size = 12,
    this.label,
  });

  final StatusKind kind;
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final semantic = label ??
        switch (kind) {
          StatusKind.live => 'Live',
          StatusKind.stale => 'Stale',
          StatusKind.unavailable => 'Unavailable',
        };

    return Semantics(
      label: semantic,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _StatusDotPainter(kind: kind, color: p.fg),
        ),
      ),
    );
  }
}

class _StatusDotPainter extends CustomPainter {
  const _StatusDotPainter({required this.kind, required this.color});

  final StatusKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - 1.5) / 2;

    switch (kind) {
      case StatusKind.live:
        canvas.drawCircle(
          center,
          radius,
          Paint()
            ..color = color
            ..style = PaintingStyle.fill,
        );
      case StatusKind.stale:
        canvas.drawCircle(
          center,
          radius,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      case StatusKind.unavailable:
        final circle = Path()
          ..addOval(Rect.fromCircle(center: center, radius: radius));
        final paint = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.25;
        for (final PathMetric metric in circle.computeMetrics()) {
          var distance = 0.0;
          const dash = 3.0;
          const gap = 2.5;
          while (distance < metric.length) {
            final end = (distance + dash).clamp(0.0, metric.length);
            canvas.drawPath(metric.extractPath(distance, end), paint);
            distance += dash + gap;
          }
        }
    }
  }

  @override
  bool shouldRepaint(covariant _StatusDotPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.color != color;
}

/// Opens a scrollable soft monochrome modal bottom sheet (`28` radius top).
Future<T?> showBwSheet<T>({
  required BuildContext context,
  required String title,
  required Widget child,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.bw.sheetBg,
    elevation: 0,
    shape: const RoundedRectangleBorder(
      borderRadius: BwRadius.sheetTopBorder,
    ),
    builder: (ctx) => BwSheet(title: title, child: child),
  );
}

/// Soft monochrome sheet container with pill drag handle and scrollable body.
class BwSheet extends StatelessWidget {
  const BwSheet({
    super.key,
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          BwSpace.l,
          BwSpace.s,
          BwSpace.l,
          BwSpace.l + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: BwSpace.l),
                decoration: BoxDecoration(
                  color: p.fgMuted,
                  borderRadius: BwRadius.pillBorder,
                ),
              ),
            ),
            Text(title, style: BwType.title(p.fg)),
            const SizedBox(height: BwSpace.m),
            child,
          ],
        ),
      ),
    );
  }
}

/// Flat monochrome skeleton block for loading states (never use spinners).
class Skeleton extends StatelessWidget {
  const Skeleton({
    super.key,
    this.width = double.infinity,
    this.height = 16,
    this.radius = BwRadius.control,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.bw.skeleton,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// Plain monochrome empty or error state with optional retry/primary action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.statusKind = StatusKind.unavailable,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final StatusKind statusKind;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(BwSpace.l),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BwRadius.cardBorder,
        border: Border.all(color: p.border, width: BwBorder.width),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatusDot(kind: statusKind, size: 16),
          const SizedBox(height: BwSpace.m),
          Text(title, style: BwType.title(p.fg)),
          const SizedBox(height: BwSpace.s),
          Text(message, style: BwType.body(p.fgSecondary)),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: BwSpace.m),
            BwButton(
              label: actionLabel!,
              variant: BwButtonVariant.secondary,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}
