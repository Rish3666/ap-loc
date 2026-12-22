import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Pure color mapping for selected Availability chips (only selected chip is
/// colored; unselected chips remain neutral glass pills).
({Color bg, Color fg}) availabilityChipColors(Availability availability) {
  return switch (availability) {
    Availability.free => (bg: KnockAccents.freeGreen, fg: BwColors.black),
    Availability.busy => (bg: KnockAccents.busyOrange, fg: BwColors.black),
    Availability.offDuty => (bg: KnockAccents.offDutyRed, fg: BwColors.white),
    Availability.inClass => (bg: BwColors.white, fg: BwColors.black),
  };
}

String _firstNameOf(String displayName) {
  var cleaned = displayName.trim();
  for (final prefix in const <String>['Dr. ', 'Prof. ', 'Mr. ', 'Ms. ', 'Mrs. ']) {
    if (cleaned.toLowerCase().startsWith(prefix.toLowerCase())) {
      cleaned = cleaned.substring(prefix.length).trim();
    }
  }
  if (cleaned.isEmpty) return '';
  return cleaned.split(RegExp(r'\s+')).first;
}

String _greetingForHour(int hour) {
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  return 'Good evening';
}

/// Final **PinHere** Home screen (no Detected Place card, no fake data):
/// - `PinHere` header + theme cycler + status pill
/// - Battery exemption banner (only when not exempted)
/// - Greeting + single honest status line
/// - Sharing tile & Pause tile (side-by-side, radius `24`)
/// - Availability chips with active semantic colors (`200 ms` animated)
/// - Optional Note field (auto-saves on blur / `500 ms` debounce, no Save button)
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({
    super.key,
    this.onOpenPauseSheet,
  });

  final VoidCallback? onOpenPauseSheet;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with AutomaticKeepAliveClientMixin {
  late final TextEditingController _noteController;
  late final FocusNode _noteFocusNode;
  Timer? _noteDebounce;
  String? _lastSyncedNote;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController();
    _noteFocusNode = FocusNode()..addListener(_onNoteFocusChange);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final prof = ref.read(professorProvider).value;
      if (prof != null) _syncNote(prof.note);
    });
  }

  @override
  void dispose() {
    _noteDebounce?.cancel();
    _noteFocusNode.removeListener(_onNoteFocusChange);
    _noteFocusNode.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _syncNote(String note) {
    if (_lastSyncedNote == note) return;
    final canReplace =
        !_noteFocusNode.hasFocus || _noteController.text == (_lastSyncedNote ?? '');
    _lastSyncedNote = note;
    if (!canReplace) return;
    _noteController.value = TextEditingValue(
      text: note,
      selection: TextSelection.collapsed(offset: note.length),
    );
  }

  void _onNoteFocusChange() {
    if (!_noteFocusNode.hasFocus) {
      _saveNoteNow();
    }
  }

  void _onNoteChanged(String _) {
    _noteDebounce?.cancel();
    _noteDebounce = Timer(const Duration(milliseconds: 500), _saveNoteNow);
  }

  Future<void> _saveNoteNow() async {
    _noteDebounce?.cancel();
    final trimmed = _noteController.text.trim();
    if (trimmed == (_lastSyncedNote ?? '')) return;
    _lastSyncedNote = trimmed;
    await ref.read(professorProvider.notifier).setNote(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = context.bw;
    final prefs = ref.watch(appPrefsProvider);
    final profAsync = ref.watch(professorProvider);
    final batteryAsync = ref.watch(batteryExemptProvider);
    final now = ref.watch(clockProvider)();

    ref.listen<AsyncValue<Professor>>(professorProvider, (_, next) {
      final prof = next.value;
      if (prof != null) _syncNote(prof.note);
    });

    final fallbackName =
        formatProfessorDisplayName(prefs.profileTitle, prefs.profileName);
    final showBatteryBanner =
        batteryAsync.value == false && !prefs.batteryBannerDismissed;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            BwSpace.m,
            BwSpace.s,
            BwSpace.m,
            BwSpace.navBottomPadding(context),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: BwSpace.maxContentWidth,
              ),
              child: profAsync.when(
                loading: () => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    KnockHeader(
                      themeMode: prefs.themeMode,
                      onCycleTheme: () =>
                          ref.read(appPrefsProvider.notifier).cycleThemeMode(),
                      statusText: 'Off',
                      isLive: false,
                    ),
                    const SizedBox(height: BwSpace.l),
                    const GlassCard(
                      child: Skeleton(height: 88, radius: BwRadius.control),
                    ),
                  ],
                ),
                error: (_, _) => EmptyState(
                  title: 'Could not load status',
                  message: 'Tap Retry to try again.',
                  actionLabel: 'Retry',
                  onAction: () => ref.invalidate(professorProvider),
                ),
                data: (prof) {
                  final isPaused = prof.isPaused;
                  final isLive = prof.isSharing && !isPaused;
                  final pillText = isPaused
                      ? 'Paused'
                      : (prof.isSharing ? 'Sharing' : 'Off');

                  final pausedUntil = prof.pausedUntil;
                  final statusLine = isPaused
                      ? (pausedUntil != null
                          ? 'Paused until ${formatTimeOfDay(pausedUntil.hour, pausedUntil.minute)}'
                          : 'Paused')
                      : (prof.isSharing ? 'Sharing is on' : 'Sharing is off');

                  final firstName = _firstNameOf(
                    prof.name.isNotEmpty ? prof.name : fallbackName,
                  );
                  final greeting = firstName.isEmpty
                      ? _greetingForHour(now.hour)
                      : '${_greetingForHour(now.hour)}, $firstName';

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      KnockHeader(
                        themeMode: prefs.themeMode,
                        onCycleTheme: () => ref
                            .read(appPrefsProvider.notifier)
                            .cycleThemeMode(),
                        statusText: pillText,
                        isLive: isLive,
                      ),
                      if (showBatteryBanner) ...[
                        const SizedBox(height: BwSpace.m),
                        GlassCard(
                          radius: BwRadius.tile,
                          padding: const EdgeInsets.all(BwSpace.m),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Set battery to Unrestricted so PinHere keeps working with the screen off.',
                                style: BwType.bodyStrong(p.fg),
                              ),
                              const SizedBox(height: BwSpace.m),
                              Wrap(
                                spacing: BwSpace.s,
                                runSpacing: BwSpace.s,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  BwButton(
                                    label: 'Open battery settings',
                                    expand: false,
                                    onPressed: () => ref
                                        .read(batteryExemptProvider.notifier)
                                        .openSettings(),
                                  ),
                                  TextButton(
                                    onPressed: () => ref
                                        .read(appPrefsProvider.notifier)
                                        .dismissBatteryBanner(),
                                    child: Text(
                                      "I've done it",
                                      style: BwType.bodyStrong(p.fgMuted),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: BwSpace.l),
                      Semantics(
                        header: true,
                        child: Text(greeting, style: BwType.greeting(p.fg)),
                      ),
                      const SizedBox(height: BwSpace.xxs),
                      AnimatedSwitcher(
                        duration: BwMotion.resolve(
                          context,
                          const Duration(milliseconds: 180),
                        ),
                        switchInCurve: BwMotion.curve,
                        switchOutCurve: BwMotion.curve,
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.2),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        ),
                        child: Align(
                          key: ValueKey<String>(statusLine),
                          alignment: Alignment.centerLeft,
                          child: Text(statusLine, style: BwType.monoMeta(p.fgMuted)),
                        ),
                      ),
                      const SizedBox(height: BwSpace.l),
                      const SectionLabel('SHARING'),
                      const SizedBox(height: BwSpace.s),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _SharingGlassTile(
                                value: prof.isSharing,
                                stateText: isPaused
                                    ? 'Paused'
                                    : (prof.isSharing
                                        ? 'Visible to students'
                                        : 'Not visible'),
                                onChanged: (enabled) => ref
                                    .read(professorProvider.notifier)
                                    .setSharing(enabled),
                              ),
                            ),
                            const SizedBox(width: BwSpace.m),
                            Expanded(
                              child: _PauseGlassTile(
                                isPaused: isPaused,
                                pausedUntil: pausedUntil,
                                onTap: isPaused
                                    ? () => ref
                                        .read(professorProvider.notifier)
                                        .resumeSharing()
                                    : () => widget.onOpenPauseSheet?.call(),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: BwSpace.l),
                      const SectionLabel('AVAILABILITY'),
                      const SizedBox(height: BwSpace.s),
                      _AvailabilitySlidingPill(
                        selected: prof.availability,
                        onSelected: (option) => ref
                            .read(professorProvider.notifier)
                            .setAvailability(option),
                      ),
                      const SizedBox(height: BwSpace.l),
                      const SectionLabel('NOTE'),
                      const SizedBox(height: BwSpace.s),
                      GlassCard(
                        radius: BwRadius.tile,
                        padding: const EdgeInsets.all(BwSpace.m),
                        child: TextField(
                          controller: _noteController,
                          focusNode: _noteFocusNode,
                          maxLines: 1,
                          maxLength: 100,
                          buildCounter: (
                            _, {
                            required currentLength,
                            required isFocused,
                            maxLength,
                          }) =>
                              null,
                          onChanged: _onNoteChanged,
                          onSubmitted: (_) => _saveNoteNow(),
                          style: BwType.body(p.fg),
                          decoration: const InputDecoration(
                            hintText: 'Optional note for students',
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PressScaleTile extends StatefulWidget {
  const _PressScaleTile({
    required this.onTap,
    required this.child,
  });

  final VoidCallback onTap;
  final Widget child;

  @override
  State<_PressScaleTile> createState() => _PressScaleTileState();
}

class _PressScaleTileState extends State<_PressScaleTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final duration = BwMotion.resolve(context, BwMotion.fast);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: duration,
        curve: BwMotion.curve,
        child: widget.child,
      ),
    );
  }
}

class _SharingGlassTile extends StatelessWidget {
  const _SharingGlassTile({
    required this.value,
    required this.stateText,
    required this.onChanged,
  });

  final bool value;
  final String stateText;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Semantics(
      toggled: value,
      excludeSemantics: true,
      label: 'Sharing. $stateText',
      onTap: () => onChanged(!value),
      child: _PressScaleTile(
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(!value);
        },
        child: GlassCard(
          radius: BwRadius.tile,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text('Sharing', style: BwType.leadStrong(p.fg)),
                  ),
                  const SizedBox(width: BwSpace.s),
                  BwSwitchTrack(value: value),
                ],
              ),
              const SizedBox(height: BwSpace.l),
              Text(stateText, style: BwType.body(p.fgMuted)),
            ],
          ),
        ),
      ),
    );
  }
}

class _PauseGlassTile extends StatelessWidget {
  const _PauseGlassTile({
    required this.isPaused,
    required this.pausedUntil,
    required this.onTap,
  });

  final bool isPaused;
  final DateTime? pausedUntil;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final until = pausedUntil;
    final pauseLabel = isPaused
        ? (until != null
            ? 'Paused until ${formatTimeOfDay(until.hour, until.minute)}'
            : 'Paused')
        : 'Hide temporarily';

    return Semantics(
      button: true,
      excludeSemantics: true,
      label: isPaused ? '$pauseLabel. Resume.' : 'Pause sharing.',
      onTap: onTap,
      child: _PressScaleTile(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: GlassCard(
          radius: BwRadius.tile,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      isPaused ? 'Paused' : 'Pause',
                      style: BwType.leadStrong(p.fg),
                    ),
                  ),
                  Icon(
                    isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                    size: 22,
                    color: p.fgMuted,
                  ),
                ],
              ),
              const SizedBox(height: BwSpace.l),
              if (isPaused) ...[
                Text(pauseLabel, style: BwType.monoMeta(p.fgSecondary)),
                const SizedBox(height: BwSpace.s),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: BwSpace.m,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: p.primaryBtnBg,
                    borderRadius: BwRadius.pillBorder,
                  ),
                  child: Text(
                    'Resume',
                    style: BwType.captionStrong(p.primaryBtnFg),
                  ),
                ),
              ] else
                Text(pauseLabel, style: BwType.body(p.fgMuted)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dark glass capsule track with a GPU-translated sliding pill thumb for
/// [Availability] supporting both tap and 1:1 horizontal drag-scrubbing.
class _AvailabilitySlidingPill extends StatefulWidget {
  const _AvailabilitySlidingPill({
    required this.selected,
    required this.onSelected,
  });

  final Availability selected;
  final ValueChanged<Availability> onSelected;

  @override
  State<_AvailabilitySlidingPill> createState() =>
      _AvailabilitySlidingPillState();
}

class _AvailabilitySlidingPillState extends State<_AvailabilitySlidingPill>
    with SingleTickerProviderStateMixin {
  static const List<Availability> _options = Availability.values;
  static const double _inset = 4.0;
  static const double _trackHeight = 52.0;

  late final AnimationController _snapController;
  double _currentIndex = 0.0;
  double _snapFrom = 0.0;
  double _snapTo = 0.0;
  bool _dragging = false;
  int _lastHapticIndex = 0;

  @override
  void initState() {
    super.initState();
    _currentIndex = _options.indexOf(widget.selected).toDouble();
    _lastHapticIndex = _currentIndex.round();
    _snapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    )..addListener(() {
        final t = Curves.easeOutCubic.transform(_snapController.value);
        setState(() {
          _currentIndex = _snapFrom + (_snapTo - _snapFrom) * t;
        });
      });
  }

  @override
  void didUpdateWidget(covariant _AvailabilitySlidingPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected && !_dragging) {
      _animateTo(_options.indexOf(widget.selected).toDouble());
    }
  }

  void _animateTo(double target) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _snapController.stop();
      setState(() => _currentIndex = target);
      return;
    }
    _snapFrom = _currentIndex;
    _snapTo = target;
    _snapController.forward(from: 0.0);
  }

  void _selectIndex(int idx) {
    final clamped = idx.clamp(0, _options.length - 1);
    final option = _options[clamped];
    HapticFeedback.selectionClick();
    _animateTo(clamped.toDouble());
    if (option != widget.selected) {
      widget.onSelected(option);
    }
  }

  @override
  void dispose() {
    _snapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final count = _options.length;
    final nearestIdx = _currentIndex.round().clamp(0, count - 1);
    final activeColors = availabilityChipColors(_options[nearestIdx]);

    return RepaintBoundary(
      child: Container(
        height: _trackHeight,
        padding: const EdgeInsets.all(_inset),
        decoration: BoxDecoration(
          color: p.glassFill,
          borderRadius: BwRadius.pillBorder,
          border: Border.all(color: p.glassBorder, width: BwBorder.width),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final slotWidth = constraints.maxWidth / count;

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (details) {
                _snapController.stop();
                _dragging = true;
                final idx = ((details.localPosition.dx - slotWidth * 0.5) /
                        slotWidth)
                    .clamp(0.0, (count - 1).toDouble());
                _lastHapticIndex = idx.round();
                setState(() => _currentIndex = idx);
              },
              onHorizontalDragUpdate: (details) {
                final next =
                    (_currentIndex + details.delta.dx / slotWidth)
                        .clamp(0.0, (count - 1).toDouble());
                final hovered = next.round();
                if (hovered != _lastHapticIndex) {
                  _lastHapticIndex = hovered;
                  HapticFeedback.selectionClick();
                }
                setState(() => _currentIndex = next);
              },
              onHorizontalDragEnd: (_) {
                _dragging = false;
                final snapIdx = _currentIndex.round().clamp(0, count - 1);
                _selectIndex(snapIdx);
              },
              onHorizontalDragCancel: () {
                _dragging = false;
                _animateTo(_options.indexOf(widget.selected).toDouble());
              },
              child: Stack(
                children: [
                  Transform.translate(
                    offset: Offset(_currentIndex * slotWidth, 0),
                    child: AnimatedContainer(
                      duration: BwMotion.resolve(
                        context,
                        const Duration(milliseconds: 180),
                      ),
                      curve: Curves.easeOutCubic,
                      width: slotWidth,
                      height: double.infinity,
                      decoration: BoxDecoration(
                        color: activeColors.bg,
                        borderRadius: BwRadius.pillBorder,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < count; i++)
                        Expanded(
                          child: _AvailabilitySegmentLabel(
                            availability: _options[i],
                            proximity: (1.0 - (_currentIndex - i).abs())
                                .clamp(0.0, 1.0),
                            selected: widget.selected == _options[i],
                            activeFg: activeColors.fg,
                            idleFg: p.fgMuted,
                            onTap: () => _selectIndex(i),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _AvailabilitySegmentLabel extends StatelessWidget {
  const _AvailabilitySegmentLabel({
    required this.availability,
    required this.proximity,
    required this.selected,
    required this.activeFg,
    required this.idleFg,
    required this.onTap,
  });

  final Availability availability;
  final double proximity;
  final bool selected;
  final Color activeFg;
  final Color idleFg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Color.lerp(idleFg, activeFg, proximity) ?? idleFg;
    final emphasized = proximity > 0.5;

    return Semantics(
      button: true,
      selected: selected,
      excludeSemantics: true,
      label: selected ? '${availability.label}, selected' : availability.label,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (emphasized) ...[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    availability.label,
                    maxLines: 1,
                    style: emphasized
                        ? BwType.captionStrong(color)
                        : BwType.caption(color),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
