import 'package:flutter/services.dart';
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

/// Clamps custom pause duration to `1 min .. 12 hours (720 min)` with 1-min precision.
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

enum _CustomPauseMode { duration, untilTime }

class _PauseSheetBody extends ConsumerStatefulWidget {
  const _PauseSheetBody();

  @override
  ConsumerState<_PauseSheetBody> createState() => _PauseSheetBodyState();
}

class _PauseSheetBodyState extends ConsumerState<_PauseSheetBody> {
  static const int _minMinutes = 1;
  static const int _maxMinutes = 12 * 60;

  late final TextEditingController _minutesController;
  bool _showCustom = false;
  _CustomPauseMode _customMode = _CustomPauseMode.duration;
  int _customMinutes = 30;
  TimeOfDay? _pickedTime;
  bool _busy = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _minutesController = TextEditingController(text: '$_customMinutes');
  }

  @override
  void dispose() {
    _minutesController.dispose();
    super.dispose();
  }

  void _setMinutes(int value) {
    final clamped = value.clamp(_minMinutes, _maxMinutes);
    setState(() {
      _customMinutes = clamped;
      final text = '$clamped';
      _minutesController.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    });
  }

  void _onMinutesChanged(String raw) {
    final parsed = int.tryParse(raw.trim());
    if (parsed == null) return;
    setState(() {
      _customMinutes = parsed.clamp(_minMinutes, _maxMinutes);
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

  Future<void> _pickUntilTime(DateTime now) async {
    final initial = _pickedTime ??
        TimeOfDay.fromDateTime(now.add(const Duration(minutes: 60)));
    final selected = await showTimePicker(
      context: context,
      initialTime: initial,
      initialEntryMode: TimePickerEntryMode.input,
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
    final resume15 = now.add(const Duration(minutes: 15));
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
                  Text('Minutes (1–720)', style: BwType.captionStrong(p.fgMuted)),
                  const SizedBox(height: BwSpace.s),
                  Row(
                    children: [
                      _DeltaPill(
                        label: '-5',
                        onTap: _customMinutes > _minMinutes
                            ? () => _setMinutes(_customMinutes - 5)
                            : null,
                      ),
                      const SizedBox(width: BwSpace.s),
                      Expanded(
                        child: TextField(
                          controller: _minutesController,
                          autofocus: true,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          style: BwType.title(p.fg),
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          onChanged: _onMinutesChanged,
                          decoration: const InputDecoration(
                            hintText: '30',
                            suffixText: 'min',
                          ),
                        ),
                      ),
                      const SizedBox(width: BwSpace.s),
                      _DeltaPill(
                        label: '+5',
                        onTap: _customMinutes < _maxMinutes
                            ? () => _setMinutes(_customMinutes + 5)
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
            BwRow(
              title: 'Resume time',
              subtitle: timeResult.isTomorrow
                  ? 'Time passed today — pauses until tomorrow'
                  : 'Tap to type any time',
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
          title: '15 min',
          subtitle: 'Until ${formatTimeOfDay(resume15.hour, resume15.minute)}',
          trailing: Text('Pause', style: BwType.bodyStrong(p.fgSecondary)),
          onTap: _busy ? null : () => _applyPause(const Duration(minutes: 15)),
        ),
        const SizedBox(height: BwSpace.s),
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
          subtitle: 'Type minutes or pick a time',
          trailing: Icon(Icons.chevron_right_rounded, color: p.fgMuted),
          onTap: _busy ? null : () => setState(() => _showCustom = true),
        ),
      ],
    );
  }
}

class _DeltaPill extends StatelessWidget {
  const _DeltaPill({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: '$label minutes',
      child: Opacity(
        opacity: enabled ? 1.0 : BwMotion.disabledOpacity,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(
              minWidth: 52,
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
