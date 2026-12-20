import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'update_sheet.dart';

/// Final **PinHere** Settings screen:
/// - `PinHere` header + theme cycler + status pill
/// - `APPEARANCE` card (`OLED Dark`, `Morning`, `System` + description)
/// - `PROFILE` card (name, department, email, Edit profile)
/// - `SCHEDULE` auto-off time (`showSimpleTimeSheet`, no presets!)
/// - `BATTERY` row (`Allowed` / `Not allowed` + `Open settings`)
/// - `ACCOUNT` (`Delete my data`, `Sign out`)
/// - Hidden Diagnostics entry (5 taps on version footer)
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    super.key,
    this.onEditProfile,
    this.onOpenDiagnostics,
    this.onReplayIntro,
    this.onSignedOut,
  });

  final VoidCallback? onEditProfile;
  final VoidCallback? onOpenDiagnostics;
  final VoidCallback? onReplayIntro;
  final VoidCallback? onSignedOut;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
    with AutomaticKeepAliveClientMixin {
  int _versionTapCount = 0;
  bool _debugUnlocked = false;
  bool _checkingUpdate = false;
  String? _updateMessage;
  String _installedVersion = KnockBrand.version;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadVersion());
  }

  Future<void> _loadVersion() async {
    final version = await ref.read(updateServiceProvider).platform.getVersionName();
    if (!mounted || version == '0.0.0') return;
    setState(() => _installedVersion = version);
  }

  Future<void> _checkUpdatesManual() async {
    if (_checkingUpdate) return;
    setState(() {
      _checkingUpdate = true;
      _updateMessage = null;
    });

    final updater = ref.read(updateServiceProvider);
    final prefs = ref.read(preferencesStoreProvider);
    final version = await updater.platform.getVersionName();
    final effectiveVersion = version == '0.0.0' ? _installedVersion : version;

    final outcome = await updater.checkForUpdates(
      currentVersion: effectiveVersion,
    );
    await prefs.setUpdateLastCheck(DateTime.now());
    if (outcome.etag != null) {
      await prefs.setUpdateEtag(outcome.etag);
    }

    if (!mounted) return;
    setState(() {
      _checkingUpdate = false;
      _installedVersion = effectiveVersion;
      _updateMessage = outcome.result.message;
    });

    final release = outcome.result.release;
    if (outcome.result.status == UpdateCheckStatus.updateAvailable &&
        release != null) {
      await showUpdateSheet(
        context,
        ref,
        release: release,
        onSnooze: () => prefs.setUpdateSnooze(
          release.version,
          DateTime.now().add(UpdateConfig.snoozeDuration),
        ),
        onPendingInstall: () {},
      );
    }
  }

  @override
  bool get wantKeepAlive => true;

  void _handleVersionTap() {
    _versionTapCount += 1;
    if (_versionTapCount >= 5 && !_debugUnlocked) {
      setState(() => _debugUnlocked = true);
    }
  }

  Future<void> _pickAutoOffTime(int currentHour, int currentMinute) async {
    final picked = await showSimpleTimeSheet(
      context,
      title: 'Auto-off time',
      initialTime: TimeOfDay(hour: currentHour, minute: currentMinute),
      confirmLabel: 'Save',
    );
    if (picked == null || !mounted) return;
    await ref
        .read(appPrefsProvider.notifier)
        .setAutoOffTime(picked.hour, picked.minute);
  }

  Future<void> _confirmDeleteData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete my data?'),
        content: const Text(
          'This removes your profile, note, and schedule from this phone. '
          'This cannot be undone.',
        ),
        actionsOverflowButtonSpacing: BwSpace.s,
        actions: [
          BwButton(
            label: 'Cancel',
            variant: BwButtonVariant.secondary,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          BwButton(
            label: 'Delete my data',
            variant: BwButtonVariant.destructive,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(professorProvider.notifier).deleteMyData();
    if (!mounted) return;
    widget.onSignedOut?.call();
  }

  Future<void> _handleSignOut() async {
    await ref.read(professorProvider.notifier).signOut();
    if (!mounted) return;
    widget.onSignedOut?.call();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = context.bw;
    final prefs = ref.watch(appPrefsProvider);
    final prof = ref.watch(professorProvider).value;
    final batteryAllowed = ref.watch(batteryExemptProvider).value ?? false;

    final isPaused = prof?.isPaused ?? false;
    final isLive = (prof?.isSharing ?? false) && !isPaused;
    final pillText = isPaused
        ? 'Paused'
        : ((prof?.isSharing ?? false) ? 'Sharing' : 'Off');

    final displayName =
        formatProfessorDisplayName(prefs.profileTitle, prefs.profileName);
    final autoOffLabel = formatTimeOfDay(prefs.autoOffHour, prefs.autoOffMinute);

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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  KnockHeader(
                    themeMode: prefs.themeMode,
                    onCycleTheme: () =>
                        ref.read(appPrefsProvider.notifier).cycleThemeMode(),
                    statusText: pillText,
                    isLive: isLive,
                  ),
                  const SizedBox(height: BwSpace.l),
                  const SectionLabel('APPEARANCE'),
                  const SizedBox(height: BwSpace.s),
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        BwSegmented<AppThemeMode>(
                          options: const <BwSegmentOption<AppThemeMode>>[
                            BwSegmentOption(
                              value: AppThemeMode.oledDark,
                              label: 'OLED Dark',
                            ),
                            BwSegmentOption(
                              value: AppThemeMode.morning,
                              label: 'Morning',
                            ),
                            BwSegmentOption(
                              value: AppThemeMode.system,
                              label: 'System',
                            ),
                          ],
                          selected: prefs.themeMode,
                          semanticsLabel: 'App theme',
                          onChanged: (mode) => ref
                              .read(appPrefsProvider.notifier)
                              .setThemeMode(mode),
                        ),
                        const SizedBox(height: BwSpace.m),
                        Text(
                          prefs.themeMode.description,
                          style: BwType.body(p.fgMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: BwSpace.l),
                  const SectionLabel('PROFILE'),
                  const SizedBox(height: BwSpace.s),
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName.isNotEmpty ? displayName : 'No profile',
                          style: BwType.title(p.fg),
                        ),
                        if (prefs.profileDepartment.isNotEmpty) ...[
                          const SizedBox(height: BwSpace.xxs),
                          Text(
                            prefs.profileDepartment,
                            style: BwType.body(p.fgSecondary),
                          ),
                        ],
                        if (prefs.profileEmail.isNotEmpty) ...[
                          const SizedBox(height: BwSpace.xxs),
                          Text(
                            prefs.profileEmail,
                            style: BwType.monoMeta(p.fgMuted),
                          ),
                        ],
                        const SizedBox(height: BwSpace.m),
                        BwButton(
                          label: 'Edit profile',
                          variant: BwButtonVariant.secondary,
                          expand: false,
                          onPressed: widget.onEditProfile,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: BwSpace.l),
                  const SectionLabel('SCHEDULE'),
                  const SizedBox(height: BwSpace.s),
                  BwRow(
                    title: 'Auto-off time',
                    subtitle: 'Stops sharing every day at $autoOffLabel',
                    trailing: Text(
                      autoOffLabel,
                      style: BwType.monoMeta(p.fg),
                    ),
                    onTap: () => _pickAutoOffTime(
                      prefs.autoOffHour,
                      prefs.autoOffMinute,
                    ),
                  ),
                  const SizedBox(height: BwSpace.l),
                  const SectionLabel('BATTERY'),
                  const SizedBox(height: BwSpace.s),
                  GlassCard(
                    radius: BwRadius.tile,
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Background running',
                                style: BwType.bodyStrong(p.fg),
                              ),
                              const SizedBox(height: BwSpace.xxs),
                              Text(
                                batteryAllowed ? 'Looks allowed' : 'Not set yet',
                                style: BwType.monoMeta(p.fgMuted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: BwSpace.s),
                        BwButton(
                          label: 'Open battery settings',
                          variant: BwButtonVariant.secondary,
                          expand: false,
                          onPressed: () => ref
                              .read(batteryExemptProvider.notifier)
                              .openSettings(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: BwSpace.l),
                  const SectionLabel('UPDATES'),
                  const SizedBox(height: BwSpace.s),
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Current version',
                              style: BwType.bodyStrong(p.fg),
                            ),
                            Text(
                              'v$_installedVersion',
                              style: BwType.monoMeta(p.fgMuted),
                            ),
                          ],
                        ),
                        const SizedBox(height: BwSpace.xxs),
                        Text(
                          'GitHub Releases · knock-v*',
                          style: BwType.monoMeta(p.fgMuted),
                        ),
                        const SizedBox(height: BwSpace.m),
                        BwButton(
                          label: _checkingUpdate
                              ? 'Checking...'
                              : 'Check for updates',
                          onPressed: _checkingUpdate ? null : _checkUpdatesManual,
                        ),
                        if (_updateMessage != null) ...[
                          const SizedBox(height: BwSpace.s),
                          Text(
                            _updateMessage!,
                            style: BwType.monoMeta(p.fgSecondary),
                          ),
                        ],
                        const SizedBox(height: BwSpace.s),
                        BwButton(
                          label: 'Open Releases',
                          variant: BwButtonVariant.secondary,
                          onPressed: () => ref
                              .read(updateServiceProvider)
                              .platform
                              .openUrl(UpdateConfig.releasesWebUrl),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: BwSpace.l),
                  const SectionLabel('ACCOUNT'),
                  const SizedBox(height: BwSpace.s),
                  BwButton(
                    label: 'Delete my data',
                    variant: BwButtonVariant.destructive,
                    onPressed: _confirmDeleteData,
                  ),
                  const SizedBox(height: BwSpace.s),
                  BwButton(
                    label: 'Sign out',
                    variant: BwButtonVariant.secondary,
                    onPressed: _handleSignOut,
                  ),
                  if (_debugUnlocked) ...[
                    const SizedBox(height: BwSpace.l),
                    const SectionLabel('DEVELOPER'),
                    const SizedBox(height: BwSpace.s),
                    BwRow(
                      title: 'Replay intro',
                      subtitle: 'Plays the opening door animation again',
                      trailing: Icon(
                        Icons.play_arrow_rounded,
                        color: p.fgMuted,
                      ),
                      onTap: widget.onReplayIntro,
                    ),
                    const SizedBox(height: BwSpace.s),
                    BwRow(
                      title: 'Preview update sheet',
                      subtitle: 'Test the Update available UI',
                      trailing: Icon(
                        Icons.download_rounded,
                        color: p.fgMuted,
                      ),
                      onTap: () => showUpdateSheet(
                        context,
                        ref,
                        release: UpdateRelease(
                          tagName: 'knock-v0.0.4',
                          version: '0.0.4',
                          name: 'PinHere v0.0.4',
                          notes:
                              'Test preview of the in-app update sheet.\n\n'
                              '• Strict Supabase Auth gate\n'
                              '• Signed-in email auto-filled in Profile\n'
                              '• Clean 2-mode Pause sheet (Duration & Custom time)',
                          htmlUrl: UpdateConfig.releasesWebUrl,
                          apkUrl:
                              'https://github.com/Rish3666/ap-loc/releases/download/knock-v0.0.4/knock-0.0.4.apk',
                          apkName: 'knock-0.0.4.apk',
                          apkSizeBytes: 51900000,
                          isPreRelease: true,
                          isDraft: false,
                        ),
                        onSnooze: () {},
                        onPendingInstall: () {},
                      ),
                    ),
                    const SizedBox(height: BwSpace.s),
                    BwRow(
                      title: 'Diagnostics',
                      subtitle: 'Recent Wi-Fi scan log',
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: p.fgMuted,
                      ),
                      onTap: widget.onOpenDiagnostics,
                    ),
                  ],
                  const SizedBox(height: BwSpace.l),
                  Center(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _handleVersionTap,
                      child: Padding(
                        padding: const EdgeInsets.all(BwSpace.s),
                        child: Text(
                          '${KnockBrand.appName} ${KnockBrand.version}',
                          style: BwType.monoMeta(p.fgMuted),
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
    );
  }
}
