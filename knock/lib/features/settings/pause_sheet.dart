import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Computes the exact end [DateTime] for a chosen wall-clock time relative to
/// [now]. If that time has already passed today (or equals [now]), rolls to
/// tomorrow and sets `isTomorrow = true`.
({DateTime endTime, Duration duration, bool isTomorrow}) resolvePauseUntilTime({
  required DateTime now,
  required int hour,
  required int minute,
}) {
  final todayTarget = DateTime(now.year, now.month, now.day, hour, minute);
  final isTomorrow = !todayTarget.isAfter(now);
  final endTime = isTomorrow
      ? DateTime(now.year, now.month, now.day + 1, hour, minute)
      : todayTarget;
  return (
    endTime: endTime,
    duration: endTime.difference(now),
    isTomorrow: isTomorrow,
  );
}

/// Clamps custom pause duration to `1 min .. 12 hours (720 min)`.
Duration clampCustomPauseDuration(int totalMinutes) {
  final clamped = totalMinutes.clamp(1, 12 * 60);
  return Duration(minutes: clamped);
}

Future<void> showPauseSharingSheet(BuildContext context, WidgetRef ref) {
  return showBwSheet<void>(
    context: context,
    title: 'Pause sharing',
    child: const _PauseSheetBody(),
  );
}

enum _PauseMode { duration, customTime }

class _PauseSheetBody extends ConsumerStatefulWidget {
  const _PauseSheetBody();

  @override
  ConsumerState<_PauseSheetBody> createState() => _PauseSheetBodyState();
}

class _PauseSheetBodyState extends ConsumerState<_PauseSheetBody> {
  static const int _minMinutes = 5;
  static const int _maxMinutes = 12 * 60;

  _PauseMode _mode = _PauseMode.duration;
  int _durationMinutes = 30;
  late int _hour24;
  late int _minute;
  bool _timeInitialized = false;
  bool _busy = false;
  String? _errorMessage;

  void _ensureTimeInitialized(DateTime now) {
    if (_timeInitialized) return;
    _timeInitialized = true;
    final initial = now.add(const Duration(hours: 1));
    _hour24 = initial.hour;
    _minute = (initial.minute ~/ 5) * 5;
  }

  bool get _isPm => _hour24 >= 12;

  int get _hour12 {
    final h = _hour24 % 12;
    return h == 0 ? 12 : h;
  }

  void _stepDuration(int delta) {
    setState(() {
      _durationMinutes =
          (_durationMinutes + delta).clamp(_minMinutes, _maxMinutes);
    });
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

  Future<void> _applyPause(Duration duration) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _errorMessage = null;
    });
    try {
      await ref.read(professorProvider.notifier).pauseSharing(duration);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errorMessage = 'Sharing did not change. Try again.';
      });
    }
  }

  Future<void> _resumeSharing() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _errorMessage = null;
    });
    try {
      await ref.read(professorProvider.notifier).resumeSharing();
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errorMessage = 'Sharing is still paused. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final now = ref.watch(clockProvider)();
    _ensureTimeInitialized(now);

    final professor = ref.watch(professorProvider).value;
    final isPaused = professor?.isPaused ?? false;

    final duration = Duration(minutes: _durationMinutes);
    final timeResult = resolvePauseUntilTime(
      now: now,
      hour: _hour24,
      minute: _minute,
    );

    final effectiveDuration =
        _mode == _PauseMode.duration ? duration : timeResult.duration;
    final endDateTime =
        _mode == _PauseMode.duration ? now.add(duration) : timeResult.endTime;
    final endText = formatTimeOfDay(endDateTime.hour, endDateTime.minute);
    final tomorrowNote =
        _mode == _PauseMode.customTime && timeResult.isTomorrow
            ? ' (tomorrow)'
            : '';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isPaused) ...[
          BwButton(
            label: 'Resume sharing',
            onPressed: _busy ? null : _resumeSharing,
          ),
          const SizedBox(height: BwSpace.m),
        ],
        BwSegmented<_PauseMode>(
          options: const <BwSegmentOption<_PauseMode>>[
            BwSegmentOption(value: _PauseMode.duration, label: 'Duration'),
            BwSegmentOption(value: _PauseMode.customTime, label: 'Custom time'),
          ],
          selected: _mode,
          semanticsLabel: 'Pause mode',
          onChanged: (mode) => setState(() => _mode = mode),
        ),
        const SizedBox(height: BwSpace.m),
        if (_mode == _PauseMode.duration)
          GlassCard(
            radius: BwRadius.tile,
            child: Row(
              children: [
                _CircleControlBtn(
                  label: '-5',
                  semanticLabel: 'Decrease 5 minutes',
                  onTap: _durationMinutes > _minMinutes
                      ? () => _stepDuration(-5)
                      : null,
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      '$_durationMinutes min',
                      style: BwType.display(p.fg),
                    ),
                  ),
                ),
                _CircleControlBtn(
                  label: '+5',
                  semanticLabel: 'Increase 5 minutes',
                  onTap: _durationMinutes < _maxMinutes
                      ? () => _stepDuration(5)
                      : null,
                ),
              ],
            ),
          )
        else
          GlassCard(
            radius: BwRadius.tile,
            child: Column(
              children: [
                _StepperRow(
                  label: 'Hour',
                  value: _hour12.toString().padLeft(2, '0'),
                  onMinus: () => _stepHour(-1),
                  onPlus: () => _stepHour(1),
                ),
                const SizedBox(height: BwSpace.s),
                _StepperRow(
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
        if (_errorMessage != null) ...[
          const SizedBox(height: BwSpace.m),
          Semantics(
            liveRegion: true,
            child: GlassCard(
              radius: BwRadius.control,
              padding: const EdgeInsets.all(BwSpace.m),
              child: Text(_errorMessage!, style: BwType.body(p.fg)),
            ),
          ),
        ],
        const SizedBox(height: BwSpace.m),
        Text(
          'Students will see nothing until $endText$tomorrowNote.',
          style: BwType.monoMeta(p.fgSecondary),
        ),
        const SizedBox(height: BwSpace.m),
        BwButton(
          label: 'Pause',
          onPressed: _busy ? null : () => _applyPause(effectiveDuration),
        ),
      ],
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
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

class _CircleControlBtn extends StatelessWidget {
  const _CircleControlBtn({
    required this.label,
    required this.semanticLabel,
    required this.onTap,
  });

  final String label;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      child: Opacity(
        opacity: enabled ? 1.0 : BwMotion.disabledOpacity,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(
              minWidth: 56,
              minHeight: BwSpace.touchMin,
            ),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: BwSpace.s),
            decoration: BoxDecoration(
              color: p.selectedPillFill,
              borderRadius: BwRadius.pillBorder,
              border: Border.all(color: p.glassBorder, width: BwBorder.width),
            ),
            child: Text(label, style: BwType.bodyStrong(p.fg)),
          ),
        ),
      ),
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
