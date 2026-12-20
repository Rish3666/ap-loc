import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/location_helpers.dart';
import '../theme/bw_theme.dart';
import 'bw_widgets.dart';
import 'knock_widgets.dart';

/// Unified **PinHere** time picker supporting scroll wheel, `−`/`+` buttons, and
/// direct typing (24-hour `00–23` : `00–59`), used identically by Auto-off time
/// and Pause → Custom time.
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
  late TimeOfDay _selected = widget.initialTime;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KnockTimePickerControl(
          hour: _selected.hour,
          minute: _selected.minute,
          onChanged: (next) => setState(() => _selected = next),
        ),
        const SizedBox(height: BwSpace.m),
        Text(
          'Selected: ${formatTimeOfDay(_selected.hour, _selected.minute)}',
          textAlign: TextAlign.center,
          style: BwType.monoMeta(p.fgSecondary),
        ),
        const SizedBox(height: BwSpace.m),
        BwButton(
          label: widget.confirmLabel,
          onPressed: () => Navigator.of(context).pop(_selected),
        ),
      ],
    );
  }
}

/// Reusable scroll + button + direct-type time picker widget.
class KnockTimePickerControl extends StatefulWidget {
  const KnockTimePickerControl({
    super.key,
    required this.hour,
    required this.minute,
    required this.onChanged,
  });

  final int hour;
  final int minute;
  final ValueChanged<TimeOfDay> onChanged;

  @override
  State<KnockTimePickerControl> createState() => _KnockTimePickerControlState();
}

class _KnockTimePickerControlState extends State<KnockTimePickerControl> {
  late FixedExtentScrollController _hourScroll;
  late FixedExtentScrollController _minuteScroll;
  late TextEditingController _hourText;
  late TextEditingController _minuteText;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _hourScroll = FixedExtentScrollController(initialItem: widget.hour);
    _minuteScroll = FixedExtentScrollController(initialItem: widget.minute);
    _hourText = TextEditingController(text: widget.hour.toString().padLeft(2, '0'));
    _minuteText =
        TextEditingController(text: widget.minute.toString().padLeft(2, '0'));
  }

  @override
  void dispose() {
    _hourScroll.dispose();
    _minuteScroll.dispose();
    _hourText.dispose();
    _minuteText.dispose();
    super.dispose();
  }

  void _updateHour(int value, {bool fromScroll = false, bool fromText = false}) {
    final next = (value + 24) % 24;
    _syncing = true;
    if (!fromScroll && _hourScroll.hasClients) {
      _hourScroll.jumpToItem(next);
    }
    if (!fromText) {
      final t = next.toString().padLeft(2, '0');
      _hourText.value = TextEditingValue(
        text: t,
        selection: TextSelection.collapsed(offset: t.length),
      );
    }
    _syncing = false;
    widget.onChanged(TimeOfDay(hour: next, minute: widget.minute));
  }

  void _updateMinute(int value, {bool fromScroll = false, bool fromText = false}) {
    final next = (value + 60) % 60;
    _syncing = true;
    if (!fromScroll && _minuteScroll.hasClients) {
      _minuteScroll.jumpToItem(next);
    }
    if (!fromText) {
      final t = next.toString().padLeft(2, '0');
      _minuteText.value = TextEditingValue(
        text: t,
        selection: TextSelection.collapsed(offset: t.length),
      );
    }
    _syncing = false;
    widget.onChanged(TimeOfDay(hour: widget.hour, minute: next));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return GlassCard(
      radius: BwRadius.tile,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: _TimeWheelColumn(
              label: 'Hour',
              value: widget.hour,
              maxCount: 24,
              scrollController: _hourScroll,
              textController: _hourText,
              onStep: (delta) => _updateHour(widget.hour + delta),
              onScrollChanged: (val) {
                if (!_syncing) _updateHour(val, fromScroll: true);
              },
              onTextChanged: (raw) {
                final parsed = int.tryParse(raw);
                if (parsed != null && parsed >= 0 && parsed <= 23) {
                  _updateHour(parsed, fromText: true);
                }
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: BwSpace.s),
            child: Text(':', style: BwType.display(p.fg)),
          ),
          Expanded(
            child: _TimeWheelColumn(
              label: 'Minute',
              value: widget.minute,
              maxCount: 60,
              scrollController: _minuteScroll,
              textController: _minuteText,
              onStep: (delta) => _updateMinute(widget.minute + delta),
              onScrollChanged: (val) {
                if (!_syncing) _updateMinute(val, fromScroll: true);
              },
              onTextChanged: (raw) {
                final parsed = int.tryParse(raw);
                if (parsed != null && parsed >= 0 && parsed <= 59) {
                  _updateMinute(parsed, fromText: true);
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeWheelColumn extends StatelessWidget {
  const _TimeWheelColumn({
    required this.label,
    required this.value,
    required this.maxCount,
    required this.scrollController,
    required this.textController,
    required this.onStep,
    required this.onScrollChanged,
    required this.onTextChanged,
  });

  final String label;
  final int value;
  final int maxCount;
  final FixedExtentScrollController scrollController;
  final TextEditingController textController;
  final ValueChanged<int> onStep;
  final ValueChanged<int> onScrollChanged;
  final ValueChanged<String> onTextChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: BwType.captionStrong(p.fgMuted)),
        const SizedBox(height: BwSpace.s),
        // Direct-type numeric box (synced with wheel & buttons)
        SizedBox(
          height: 48,
          child: TextField(
            controller: textController,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: BwType.title(p.fg),
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(2),
            ],
            onChanged: onTextChanged,
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.symmetric(vertical: BwSpace.s),
            ),
          ),
        ),
        const SizedBox(height: BwSpace.s),
        // Up button (decreases: e.g. 18 -> 17)
        _SmallIconBtn(
          icon: Icons.keyboard_arrow_up_rounded,
          label: 'Previous $label',
          onTap: () => onStep(-1),
        ),
        // Scroll wheel (scroll up -> 17, scroll down -> 19)
        SizedBox(
          height: 96,
          child: ListWheelScrollView.useDelegate(
            controller: scrollController,
            itemExtent: 34,
            perspective: 0.003,
            physics: const FixedExtentScrollPhysics(),
            onSelectedItemChanged: onScrollChanged,
            childDelegate: ListWheelChildLoopingListDelegate(
              children: List<Widget>.generate(maxCount, (i) {
                final isSelected = i == value;
                return Center(
                  child: Text(
                    i.toString().padLeft(2, '0'),
                    style: isSelected
                        ? BwType.title(p.fg)
                        : BwType.body(p.fgMuted),
                  ),
                );
              }),
            ),
          ),
        ),
        // Down button (increases: e.g. 18 -> 19)
        _SmallIconBtn(
          icon: Icons.keyboard_arrow_down_rounded,
          label: 'Next $label',
          onTap: () => onStep(1),
        ),
      ],
    );
  }
}

class _SmallIconBtn extends StatelessWidget {
  const _SmallIconBtn({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: p.selectedPillFill,
            borderRadius: BwRadius.pillBorder,
          ),
          child: Icon(icon, size: 22, color: p.fg),
        ),
      ),
    );
  }
}
