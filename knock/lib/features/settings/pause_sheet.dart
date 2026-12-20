import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Computes the duration from [now] until 8:00 AM the next morning (or today
/// if [now] is before 8:00 AM).
Duration durationUntilTomorrow(DateTime now) {
  final target = now.hour < 8
      ? DateTime(now.year, now.month, now.day, 8)
      : DateTime(now.year, now.month, now.day + 1, 8);
  return target.difference(now);
}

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

/// Clamps custom pause duration to `5 min .. 12 hours` in 5-minute steps.
Duration clampCustomPauseDuration(int totalMinutes) {
  final stepped = (totalMinutes / 5).round() * 5;
  final clamped = stepped.clamp(5, 12 * 60);
  return Duration(minutes: clamped);
}

Future<void> showPauseSharingSheet(BuildContext context, WidgetRef ref) {
  return showBwSheet<void>(
    context: context,
    title: 'Pause sharing',
    child: const _PauseSheetBody(),
  );
}

enum _CustomPauseMode { duration, untilTime }

class _PauseSheetBody extends ConsumerStatefulWidget {
  const _PauseSheetBody();

  @override
  ConsumerState<_PauseSheetBody> createState() => _PauseSheetBodyState();
}

class _PauseSheetBodyState extends ConsumerState<_PauseSheetBody> {
  bool _showCustom = false;
  _CustomPauseMode _customMode = _CustomPauseMode.duration;
  int _customMinutes = 45;
  TimeOfDay? _pickedTime;
  bool _busy = false;
  String? _errorMessage;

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

  Future<void> _pickUntilTime(DateTime now) async {
    final initial = _pickedTime ??
        TimeOfDay.fromDateTime(now.add(const Duration(minutes: 60)));
    final selected = await showSimpleTimeSheet(
      context,
      title: 'Pause until',
      initialTime: initial,
      confirmLabel: 'Done',
    );
    if (selected == null || !mounted) return;
    setState(() => _pickedTime = selected);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final now = ref.watch(clockProvider)();
    final professor = ref.watch(professorProvider).value;
    final isPaused = professor?.isPaused ?? false;
    final morningLabel = now.hour < 8 ? 'Until 8:00 AM' : 'Until tomorrow';
    final morningSubtitle =
        now.hour < 8 ? 'Resumes today at 8:00 AM' : 'Resumes tomorrow at 8:00 AM';
    final resume30 = now.add(const Duration(minutes: 30));
    final resume60 = now.add(const Duration(hours: 1));

    if (_showCustom) {
      final duration = clampCustomPauseDuration(_customMinutes);
      final untilPicked = _pickedTime ??
          TimeOfDay.fromDateTime(now.add(const Duration(minutes: 60)));
      final timeResult = resolvePauseUntilTime(
        now: now,
        hour: untilPicked.hour,
        minute: untilPicked.minute,
      );

      final effectiveDuration = _customMode == _CustomPauseMode.duration
          ? duration
          : timeResult.duration;
      final endDateTime = _customMode == _CustomPauseMode.duration
          ? now.add(duration)
          : timeResult.endTime;
      final endText = formatTimeOfDay(endDateTime.hour, endDateTime.minute);
      final tomorrowNote =
          _customMode == _CustomPauseMode.untilTime && timeResult.isTomorrow
              ? ' (tomorrow)'
              : '';

      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BwSegmented<_CustomPauseMode>(
            options: const <BwSegmentOption<_CustomPauseMode>>[
              BwSegmentOption(
                value: _CustomPauseMode.duration,
                label: 'For a duration',
              ),
              BwSegmentOption(
                value: _CustomPauseMode.untilTime,
                label: 'Until a time',
              ),
            ],
            selected: _customMode,
            semanticsLabel: 'Custom pause mode',
            onChanged: (mode) => setState(() => _customMode = mode),
          ),
          const SizedBox(height: BwSpace.m),
          if (_customMode == _CustomPauseMode.duration)
            GlassCard(
              radius: BwRadius.tile,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _DurationStepperRow(
                    label: 'Hours',
                    valueText: '${_customMinutes ~/ 60}h',
                    onMinus: _customMinutes >= 65
                        ? () => setState(() => _customMinutes -= 60)
                        : null,
                    onPlus: _customMinutes + 60 <= 12 * 60
                        ? () => setState(() => _customMinutes += 60)
                        : null,
                  ),
                  const SizedBox(height: BwSpace.s),
                  _DurationStepperRow(
                    label: 'Minutes',
                    valueText: '${_customMinutes % 60}m',
                    onMinus: _customMinutes > 5
                        ? () => setState(() => _customMinutes -= 5)
                        : null,
                    onPlus: _customMinutes + 5 <= 12 * 60
                        ? () => setState(() => _customMinutes += 5)
                        : null,
                  ),
                ],
              ),
            )
          else
            BwRow(
              title: 'Resume time',
              subtitle: timeResult.isTomorrow
                  ? 'Time passed today — pauses until tomorrow'
                  : 'Pauses until later today',
              trailing: Text(
                formatTimeOfDay(untilPicked.hour, untilPicked.minute),
                style: BwType.monoMeta(p.fg),
              ),
              onTap: () => _pickUntilTime(now),
            ),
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
          const SizedBox(height: BwSpace.s),
          BwButton(
            label: 'Back',
            variant: BwButtonVariant.secondary,
            onPressed: _busy ? null : () => setState(() => _showCustom = false),
          ),
        ],
      );
    }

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
        ] else ...[
          Text(
            'Students will see nothing until the pause ends.',
            style: BwType.body(p.fgSecondary),
          ),
          const SizedBox(height: BwSpace.m),
        ],
        if (_errorMessage != null) ...[
          Semantics(
            liveRegion: true,
            child: GlassCard(
              radius: BwRadius.control,
              padding: const EdgeInsets.all(BwSpace.m),
              child: Text(_errorMessage!, style: BwType.body(p.fg)),
            ),
          ),
          const SizedBox(height: BwSpace.s),
        ],
        BwRow(
          title: '30 min',
          subtitle: 'Until ${formatTimeOfDay(resume30.hour, resume30.minute)}',
          trailing: Text('Pause', style: BwType.bodyStrong(p.fgSecondary)),
          onTap: _busy ? null : () => _applyPause(const Duration(minutes: 30)),
        ),
        const SizedBox(height: BwSpace.s),
        BwRow(
          title: '1 hour',
          subtitle: 'Until ${formatTimeOfDay(resume60.hour, resume60.minute)}',
          trailing: Text('Pause', style: BwType.bodyStrong(p.fgSecondary)),
          onTap: _busy ? null : () => _applyPause(const Duration(hours: 1)),
        ),
        const SizedBox(height: BwSpace.s),
        BwRow(
          title: morningLabel,
          subtitle: morningSubtitle,
          trailing: Text('Pause', style: BwType.bodyStrong(p.fgSecondary)),
          onTap: _busy ? null : () => _applyPause(durationUntilTomorrow(now)),
        ),
        const SizedBox(height: BwSpace.s),
        BwRow(
          title: 'Custom',
          subtitle: 'Pick a duration or specific time',
          trailing: Icon(Icons.chevron_right_rounded, color: p.fgMuted),
          onTap: _busy ? null : () => setState(() => _showCustom = true),
        ),
      ],
    );
  }
}

class _DurationStepperRow extends StatelessWidget {
  const _DurationStepperRow({
    required this.label,
    required this.valueText,
    required this.onMinus,
    required this.onPlus,
  });

  final String label;
  final String valueText;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Row(
      children: [
        Expanded(child: Text(label, style: BwType.bodyStrong(p.fg))),
        _StepperCircle(
          icon: Icons.remove_rounded,
          label: 'Decrease $label',
          onTap: onMinus,
        ),
        const SizedBox(width: BwSpace.s),
        SizedBox(
          width: 48,
          child: Text(
            valueText,
            textAlign: TextAlign.center,
            style: BwType.monoMeta(p.fg),
          ),
        ),
        const SizedBox(width: BwSpace.s),
        _StepperCircle(
          icon: Icons.add_rounded,
          label: 'Increase $label',
          onTap: onPlus,
        ),
      ],
    );
  }
}

class _StepperCircle extends StatelessWidget {
  const _StepperCircle({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: Opacity(
        opacity: enabled ? 1.0 : BwMotion.disabledOpacity,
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
      ),
    );
  }
}
