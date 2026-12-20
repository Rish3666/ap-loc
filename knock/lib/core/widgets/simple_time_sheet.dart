import 'package:material_ui/material_ui.dart';

import '../helpers/location_helpers.dart';
import '../theme/bw_theme.dart';
import 'bw_widgets.dart';
import 'knock_widgets.dart';

/// Simple glass custom time picker sheet (Hour / Minute steppers + AM/PM pills).
/// Replaces Material's radial clock dial.
Future<TimeOfDay?> showSimpleTimeSheet(
  BuildContext context, {
  required String title,
  required TimeOfDay initialTime,
  String confirmLabel = 'Save',
}) {
  return showBwSheet<TimeOfDay>(
    context: context,
    title: title,
    child: _SimpleTimeSheetBody(
      initialTime: initialTime,
      confirmLabel: confirmLabel,
    ),
  );
}

class _SimpleTimeSheetBody extends StatefulWidget {
  const _SimpleTimeSheetBody({
    required this.initialTime,
    required this.confirmLabel,
  });

  final TimeOfDay initialTime;
  final String confirmLabel;

  @override
  State<_SimpleTimeSheetBody> createState() => _SimpleTimeSheetBodyState();
}

class _SimpleTimeSheetBodyState extends State<_SimpleTimeSheetBody> {
  late int _hour24 = widget.initialTime.hour;
  late int _minute = widget.initialTime.minute;

  bool get _isPm => _hour24 >= 12;

  int get _hour12 {
    final h = _hour24 % 12;
    return h == 0 ? 12 : h;
  }

  void _stepHour(int delta) {
    setState(() {
      _hour24 = (_hour24 + delta + 24) % 24;
    });
  }

  void _stepMinute(int delta) {
    setState(() {
      _minute = (_minute + delta + 60) % 60;
    });
  }

  void _setPm(bool pm) {
    if (_isPm == pm) return;
    setState(() {
      _hour24 = pm ? (_hour24 + 12) : (_hour24 - 12);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final formatted = formatTimeOfDay(_hour24, _minute);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          radius: BwRadius.tile,
          child: Center(
            child: Text(
              formatted,
              style: BwType.display(p.fg),
            ),
          ),
        ),
        const SizedBox(height: BwSpace.m),
        GlassCard(
          radius: BwRadius.tile,
          child: Column(
            children: [
              _TimeRow(
                label: 'Hour',
                value: _hour12.toString().padLeft(2, '0'),
                onMinus: () => _stepHour(-1),
                onPlus: () => _stepHour(1),
              ),
              const SizedBox(height: BwSpace.s),
              _TimeRow(
                label: 'Minute',
                value: _minute.toString().padLeft(2, '0'),
                onMinus: () => _stepMinute(-5),
                onPlus: () => _stepMinute(5),
              ),
              const SizedBox(height: BwSpace.m),
              Row(
                children: [
                  Expanded(
                    child: _PeriodPill(
                      label: 'AM',
                      selected: !_isPm,
                      onTap: () => _setPm(false),
                    ),
                  ),
                  const SizedBox(width: BwSpace.s),
                  Expanded(
                    child: _PeriodPill(
                      label: 'PM',
                      selected: _isPm,
                      onTap: () => _setPm(true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: BwSpace.m),
        BwButton(
          label: widget.confirmLabel,
          onPressed: () => Navigator.of(context)
              .pop(TimeOfDay(hour: _hour24, minute: _minute)),
        ),
      ],
    );
  }
}

class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.label,
    required this.value,
    required this.onMinus,
    required this.onPlus,
  });

  final String label;
  final String value;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Row(
      children: [
        Expanded(child: Text(label, style: BwType.bodyStrong(p.fg))),
        _CircleIconBtn(
          icon: Icons.remove_rounded,
          semanticLabel: 'Decrease $label',
          onTap: onMinus,
        ),
        const SizedBox(width: BwSpace.s),
        SizedBox(
          width: 48,
          child: Text(
            value,
            textAlign: TextAlign.center,
            style: BwType.monoMeta(p.fg),
          ),
        ),
        const SizedBox(width: BwSpace.s),
        _CircleIconBtn(
          icon: Icons.add_rounded,
          semanticLabel: 'Increase $label',
          onTap: onPlus,
        ),
      ],
    );
  }
}

class _CircleIconBtn extends StatelessWidget {
  const _CircleIconBtn({
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Semantics(
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: p.selectedPillFill,
            shape: BoxShape.circle,
            border: Border.all(color: p.glassBorder, width: BwBorder.width),
          ),
          child: Icon(icon, size: 20, color: p.fg),
        ),
      ),
    );
  }
}

class _PeriodPill extends StatelessWidget {
  const _PeriodPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: BwSpace.touchMin),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? p.primaryBtnBg : p.glassFill,
            borderRadius: BwRadius.pillBorder,
            border: selected
                ? null
                : Border.all(color: p.glassBorder, width: BwBorder.width),
          ),
          child: Text(
            label,
            style: selected
                ? BwType.bodyStrong(p.primaryBtnFg)
                : BwType.body(p.fg),
          ),
        ),
      ),
    );
  }
}
