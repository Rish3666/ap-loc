import 'dart:async' show StreamSubscription;
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthState, SupabaseClient;

import 'core/core.dart';
import 'features/diagnostics/diagnostics.dart';
import 'features/home/home.dart';
import 'features/onboarding/onboarding.dart';
import 'features/settings/settings.dart';
import 'features/settings/update_sheet.dart';
import 'features/splash/splash.dart';

abstract final class ProfessorRoutes {
  static const String onboarding = '/onboarding';
  static const String home = '/';
  static const String editProfile = '/edit-profile';
  static const String diagnostics = '/diagnostics';
}

/// Root widget for **PinHere** with 3 persisted themes (`OLED Dark`, `Morning`,
/// `System`), aurora glass backdrop, native battery refresh on resume,
/// expired-pause auto-resume, and cold-start + replayable [SplashDoor].
class ProfessorApp extends ConsumerStatefulWidget {
  const ProfessorApp({
    super.key,
    this.skipSplash = false,
  });

  final bool skipSplash;

  @override
  ConsumerState<ProfessorApp> createState() => _ProfessorAppState();
}

class _ProfessorAppState extends ConsumerState<ProfessorApp>
    with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  int _replayCounter = 0;
  bool _pendingInstall = false;
  bool _splashCompleted = false;
  bool _updateCheckStarted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.skipSplash) {
      _splashCompleted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAutoCheckUpdate());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(batteryExemptProvider.notifier).refresh();
      ref.read(professorProvider.notifier).refresh();
      if (_pendingInstall) {
        _resumePendingInstall();
      }
    }
  }

  Future<void> _resumePendingInstall() async {
    final updater = ref.read(updateServiceProvider);
    final canInstall = await updater.platform.canInstallPackages();
    if (!canInstall) return;
    _pendingInstall = false;
    final apk = await updater.resolveCachedApkFile();
    if (await apk.exists()) {
      await updater.platform.installApk(apk.path);
    }
  }

  Future<void> _maybeAutoCheckUpdate() async {
    if (!_splashCompleted || _updateCheckStarted) return;
    _updateCheckStarted = true;

    final store = ref.read(preferencesStoreProvider);
    final now = DateTime.now();

    final updater = ref.read(updateServiceProvider);
    final version = await updater.platform.getVersionName();
    if (version == '0.0.0') return;

    final outcome = await updater.checkForUpdates(
      currentVersion: version,
      etag: store.updateEtag,
    );
    await store.setUpdateLastCheck(now);
    if (outcome.etag != null) {
      await store.setUpdateEtag(outcome.etag);
    }

    final release = outcome.result.release;
    if (!mounted ||
        outcome.result.status != UpdateCheckStatus.updateAvailable ||
        release == null) {
      return;
    }

    if (UpdateLogic.isSnoozed(
      version: release.version,
      snoozedVersion: store.updateSnoozedVersion,
      snoozedUntil: store.updateSnoozedUntil,
      now: now,
    )) {
      return;
    }

    final navContext = _navigatorKey.currentContext;
    if (navContext == null || !navContext.mounted) return;
    await showUpdateSheet(
      navContext,
      ref,
      release: release,
      onSnooze: () => store.setUpdateSnooze(
        release.version,
        DateTime.now().add(UpdateConfig.snoozeDuration),
      ),
      onPendingInstall: () => _pendingInstall = true,
    );
  }

  void _replayIntro() {
    setState(() => _replayCounter += 1);
  }

  ThemeMode _resolveThemeMode(AppThemeMode mode) => switch (mode) {
    AppThemeMode.oledDark => ThemeMode.dark,
    AppThemeMode.morning => ThemeMode.light,
    AppThemeMode.system => ThemeMode.system,
  };

  @override
  Widget build(BuildContext context) {
    final appThemeMode = ref.watch(
      appPrefsProvider.select((AppPrefsState s) => s.themeMode),
    );
    final duration = BwMotion.resolve(context, BwMotion.theme);

    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: KnockBrand.appName,
      debugShowCheckedModeBanner: false,
      themeMode: _resolveThemeMode(appThemeMode),
      theme: BwTheme.light,
      darkTheme: BwTheme.dark,
      themeAnimationDuration: duration,
      themeAnimationCurve: BwMotion.curve,
      onGenerateRoute: _onGenerateRoute,
      builder: (BuildContext context, Widget? child) {
        final bool isDark = Theme.of(context).brightness == Brightness.dark;
        final SystemUiOverlayStyle overlay = SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness:
              isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness:
              isDark ? Brightness.light : Brightness.dark,
          systemNavigationBarContrastEnforced: false,
        );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlay,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: SplashDoor(
        key: ValueKey<int>(_replayCounter),
        skip: widget.skipSplash && _replayCounter == 0,
        onFinished: () {
          _splashCompleted = true;
          _maybeAutoCheckUpdate();
        },
        destination: _ProfessorRootGate(onReplayIntro: _replayIntro),
      ),
    );
  }

  Route<void> _onGenerateRoute(RouteSettings routeSettings) {
    final Widget page = switch (routeSettings.name) {
      ProfessorRoutes.onboarding => const _OnboardingRouteView(),
      ProfessorRoutes.editProfile => const AuroraBackground(
        child: ProfileEditScreen(),
      ),
      ProfessorRoutes.diagnostics => const AuroraBackground(
        child: DiagnosticsScreen(),
      ),
      ProfessorRoutes.home || _ => _KnockShell(onReplayIntro: _replayIntro),
    };
    return bwSlideFadeRoute<void>(page: page, settings: routeSettings);
  }
}

class _ProfessorRootGate extends ConsumerStatefulWidget {
  const _ProfessorRootGate({required this.onReplayIntro});

  final VoidCallback onReplayIntro;

  @override
  ConsumerState<_ProfessorRootGate> createState() => _ProfessorRootGateState();
}

class _ProfessorRootGateState extends ConsumerState<_ProfessorRootGate> {
  StreamSubscription<AuthState>? _authSub;
  String? _checkedUserId;
  bool _restoringProfile = false;

  @override
  void initState() {
    super.initState();
    final client = ref.read(supabaseClientProvider);
    if (client != null) {
      _authSub = client.auth.onAuthStateChange.listen((_) {
        if (mounted) {
          if (client.auth.currentSession == null) {
            _checkedUserId = null;
          }
          setState(() {});
        }
      });
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  void _ensureProfileChecked(SupabaseClient client) {
    final user = client.auth.currentUser;
    if (user == null || _restoringProfile || _checkedUserId == user.id) return;
    _checkedUserId = user.id;
    _restoringProfile = true;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        await ref.read(appPrefsProvider.notifier).restoreProfileFromSupabase(
              client,
              fallbackEmail: user.email ?? '',
            );
        await ref.read(professorProvider.notifier).refresh();
      } finally {
        if (mounted) {
          setState(() => _restoringProfile = false);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final client = ref.watch(supabaseClientProvider);
    // Allow access when Supabase is off, when a live Supabase session exists,
    // or after the local demo sign-in. The demo sign-in skips all verification.
    ref.watch(appPrefsProvider);
    final demo = ref.watch(preferencesStoreProvider).demoSignedIn;
    final signedIn =
        client == null || client.auth.currentSession != null || demo;
    if (!signedIn) {
      return AuroraBackground(
        child: AuthScreen(
          onAuthenticated: () => setState(() {}),
        ),
      );
    }

    final bool ready = ref.watch(
      appPrefsProvider.select(
        (AppPrefsState p) => p.onboardingDone && p.hasProfile,
      ),
    );
    if (!ready) {
      // Check Supabase right here inside the gate (fixes the race where
      // onAuthStateChange unmounts AuthScreen before restore completes).
      if (client != null && client.auth.currentSession != null) {
        final userId = client.auth.currentUser?.id;
        if (userId != null && _checkedUserId != userId) {
          _ensureProfileChecked(client);
          return const AuroraBackground(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: Center(
                child: PinHereMark(size: 40),
              ),
            ),
          );
        }
        if (_restoringProfile) {
          return const AuroraBackground(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: Center(
                child: PinHereMark(size: 40),
              ),
            ),
          );
        }
      }
      return const _OnboardingRouteView();
    }
    return _KnockShell(onReplayIntro: widget.onReplayIntro);
  }
}

class _OnboardingRouteView extends StatelessWidget {
  const _OnboardingRouteView();

  @override
  Widget build(BuildContext context) {
    return AuroraBackground(
      child: OnboardingScreen(
        onCompleted: () {
          final NavigatorState navigator = Navigator.of(context);
          if (navigator.canPop()) {
            navigator.popUntil((Route<dynamic> route) => route.isFirst);
          }
        },
      ),
    );
  }
}

class _KnockShell extends ConsumerStatefulWidget {
  const _KnockShell({required this.onReplayIntro});

  final VoidCallback onReplayIntro;

  @override
  ConsumerState<_KnockShell> createState() => _KnockShellState();
}

class _KnockShellState extends ConsumerState<_KnockShell> {
  late final PageController _pageController;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (_selectedIndex == index && !_pageController.hasClients) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedIndex = index);
    if (_pageController.hasClients) {
      final duration = BwMotion.resolve(context, BwMotion.control);
      if (duration == Duration.zero) {
        _pageController.jumpToPage(index);
      } else {
        _pageController.animateToPage(
          index,
          duration: duration,
          curve: BwMotion.curve,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuroraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: PageView(
          controller: _pageController,
          physics: const ClampingScrollPhysics(),
          onPageChanged: (index) {
            if (_selectedIndex != index) {
              setState(() => _selectedIndex = index);
            }
          },
          children: [
            HomeScreen(
              onOpenPauseSheet: () => showPauseSharingSheet(context, ref),
            ),
            SettingsScreen(
              onEditProfile: () => Navigator.of(context)
                  .pushNamed(ProfessorRoutes.editProfile),
              onOpenDiagnostics: () => Navigator.of(context)
                  .pushNamed(ProfessorRoutes.diagnostics),
              onReplayIntro: widget.onReplayIntro,
              onSignedOut: () => Navigator.of(context)
                  .popUntil((Route<dynamic> route) => route.isFirst),
            ),
          ],
        ),
        bottomNavigationBar: Padding(
          padding: EdgeInsets.fromLTRB(
            BwSpace.navMargin,
            0,
            BwSpace.navMargin,
            BwSpace.navMargin + MediaQuery.viewPaddingOf(context).bottom,
          ),
          child: _KnockFloatingNav(
            pageController: _pageController,
            selectedIndex: _selectedIndex,
            onSelected: _selectTab,
          ),
        ),
      ),
    );
  }
}

class _KnockFloatingNav extends StatefulWidget {
  const _KnockFloatingNav({
    required this.pageController,
    required this.selectedIndex,
    required this.onSelected,
  });

  final PageController pageController;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  State<_KnockFloatingNav> createState() => _KnockFloatingNavState();
}

class _KnockFloatingNavState extends State<_KnockFloatingNav> {
  double? _dragOffset;
  int _lastHapticIndex = 0;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;

    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: BwSpace.maxContentWidth,
          minHeight: BwSpace.navHeight,
          maxHeight: BwSpace.navHeight,
        ),
        child: RepaintBoundary(
          child: ClipRRect(
            borderRadius: BwRadius.pillBorder,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              child: Container(
                height: BwSpace.navHeight,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: p.glassFill,
                  borderRadius: BwRadius.pillBorder,
                  border: Border.all(
                    color: p.glassBorder,
                    width: BwBorder.width,
                  ),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final slotWidth = constraints.maxWidth / 2;

                    return GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onHorizontalDragStart: (details) {
                        final idx = widget.selectedIndex.clamp(0, 1);
                        _lastHapticIndex = idx;
                        setState(() => _dragOffset = idx.toDouble());
                      },
                      onHorizontalDragUpdate: (details) {
                        final next =
                            ((_dragOffset ?? widget.selectedIndex.toDouble()) +
                                    details.delta.dx / slotWidth)
                                .clamp(0.0, 1.0);
                        final hovered = next.round();
                        if (hovered != _lastHapticIndex) {
                          _lastHapticIndex = hovered;
                          HapticFeedback.selectionClick();
                        }
                        if (widget.pageController.hasClients) {
                          final maxExtent =
                              widget.pageController.position.maxScrollExtent;
                          widget.pageController.jumpTo(next * maxExtent);
                        }
                        setState(() => _dragOffset = next);
                      },
                      onHorizontalDragEnd: (_) {
                        final snapIndex =
                            (_dragOffset ?? widget.selectedIndex.toDouble())
                                .round()
                                .clamp(0, 1);
                        setState(() => _dragOffset = null);
                        widget.onSelected(snapIndex);
                      },
                      onHorizontalDragCancel: () {
                        setState(() => _dragOffset = null);
                      },
                      child: Stack(
                        children: [
                          AnimatedBuilder(
                            animation: widget.pageController,
                            builder: (context, child) {
                              double page = widget.selectedIndex.toDouble();
                              if (_dragOffset != null) {
                                page = _dragOffset!;
                              } else if (widget.pageController.hasClients &&
                                  widget.pageController.position
                                      .haveDimensions) {
                                page = (widget.pageController.page ??
                                        widget.selectedIndex.toDouble())
                                    .clamp(0.0, 1.0);
                              }
                              return Transform.translate(
                                offset: Offset(page * slotWidth, 0),
                                child: child,
                              );
                            },
                            child: SizedBox(
                              width: slotWidth,
                              height: double.infinity,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: p.selectedPillFill,
                                  borderRadius: BwRadius.pillBorder,
                                ),
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _NavItem(
                                  icon: Icons.home_rounded,
                                  label: 'Home',
                                  selected: widget.selectedIndex == 0,
                                  onTap: () => widget.onSelected(0),
                                ),
                              ),
                              Expanded(
                                child: _NavItem(
                                  icon: Icons.settings_rounded,
                                  label: 'Settings',
                                  selected: widget.selectedIndex == 1,
                                  onTap: () => widget.onSelected(1),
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
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final fg = selected ? p.fg : p.fgMuted;

    return Semantics(
      button: true,
      selected: selected,
      excludeSemantics: true,
      label: label,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: BwSpace.touchMin),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22, color: fg),
              const SizedBox(width: BwSpace.s),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: selected ? BwType.bodyStrong(fg) : BwType.body(fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
