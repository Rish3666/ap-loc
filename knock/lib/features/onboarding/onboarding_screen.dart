import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'profile_setup_screen.dart';

/// Streamlined 2-screen onboarding for **Knock**:
/// 1. Set up your profile (name, department, `@woxsen.edu.in` email, optional title)
/// 2. Combined consent & permissions explanation
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({
    super.key,
    this.onCompleted,
  });

  final VoidCallback? onCompleted;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _step = 0;
  bool _requesting = false;
  bool _completing = false;
  String? _permissionError;

  Future<void> _grantAndContinue() async {
    if (_requesting || _completing) return;
    if (!ref.read(appPrefsProvider).consentAccepted) return;
    setState(() {
      _requesting = true;
      _permissionError = null;
    });
    try {
      await ref.read(permissionStateProvider.notifier).requestPermissions();
      if (!mounted) return;
      await _finishOnboarding();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _requesting = false;
        _permissionError =
            'Could not open the permission prompt. Try again, or skip for now.';
      });
    }
  }

  Future<void> _finishOnboarding() async {
    if (_completing) return;
    setState(() => _completing = true);
    // Ensure a valid email is present in appPrefsProvider before flipping
    // onboardingDone, otherwise _ProfessorRootGate keeps showing onboarding.
    final prefs = ref.read(appPrefsProvider);
    if (!isValidWoxsenEmail(prefs.profileEmail)) {
      final authEmail =
          ref.read(supabaseClientProvider)?.auth.currentUser?.email?.trim();
      final storeEmail = ref.read(preferencesStoreProvider).profileEmail.trim();
      final fallbackEmail = (authEmail != null && authEmail.isNotEmpty)
          ? authEmail
          : (storeEmail.isNotEmpty ? storeEmail : 'demo@woxsen.edu.in');
      await ref.read(appPrefsProvider.notifier).setProfileEmail(fallbackEmail);
    }
    await ref.read(appPrefsProvider.notifier).completeOnboarding();
    if (!mounted) return;
    setState(() {
      _requesting = false;
      _completing = false;
    });
    final updated = ref.read(appPrefsProvider);
    if (!updated.hasProfile) {
      setState(() => _step = 0);
      return;
    }
    widget.onCompleted?.call();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final prefs = ref.watch(appPrefsProvider);
    final duration = BwMotion.resolve(context, BwMotion.tab);

    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(BwSpace.m),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: BwSpace.maxContentWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (_step == 1)
                        BwButton(
                          label: 'Back',
                          variant: BwButtonVariant.secondary,
                          expand: false,
                          onPressed: () => setState(() => _step = 0),
                        ),
                      const Spacer(),
                      Text(
                        '${_step + 1} of 2',
                        style: BwType.captionStrong(p.fgMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: BwSpace.l),
                  AnimatedSwitcher(
                    duration: duration,
                    switchInCurve: BwMotion.curve,
                    switchOutCurve: BwMotion.curve,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0.06, 0),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: _step == 0
                        ? ProfileSetupForm(
                            key: const ValueKey<int>(0),
                            onSaved: () => setState(() => _step = 1),
                          )
                        : _ConsentAndPermissionsStep(
                            key: const ValueKey<int>(1),
                            consentAccepted: prefs.consentAccepted,
                            busy: _requesting || _completing,
                            errorMessage: _permissionError,
                            onConsentChanged: (value) => ref
                                .read(appPrefsProvider.notifier)
                                .setConsentAccepted(value),
                            onGrant: _grantAndContinue,
                            onSkip: _finishOnboarding,
                          ),
                  ),
                  const SizedBox(height: BwSpace.l),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConsentAndPermissionsStep extends StatelessWidget {
  const _ConsentAndPermissionsStep({
    super.key,
    required this.consentAccepted,
    required this.busy,
    required this.errorMessage,
    required this.onConsentChanged,
    required this.onGrant,
    required this.onSkip,
  });

  final bool consentAccepted;
  final bool busy;
  final String? errorMessage;
  final ValueChanged<bool> onConsentChanged;
  final VoidCallback onGrant;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text('Consent & permissions', style: BwType.greeting(p.fg)),
        ),
        const SizedBox(height: BwSpace.s),
        Text(
          'You control when students can see where you are.',
          style: BwType.lead(p.fgMuted),
        ),
        const SizedBox(height: BwSpace.l),
        Container(
          padding: const EdgeInsets.all(BwSpace.cardPad),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BwRadius.cardBorder,
            border: Border.all(color: p.border, width: BwBorder.width),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('What PinHere uses', style: BwType.leadStrong(p.fg)),
              const SizedBox(height: BwSpace.s),
              Text(
                '• Nearby Wi-Fi signals to detect your building, floor, or room when confident.',
                style: BwType.body(p.fgSecondary),
              ),
              const SizedBox(height: BwSpace.s),
              Text(
                '• Precise location and nearby Wi-Fi permissions, required by Android to read Wi-Fi signals.',
                style: BwType.body(p.fgSecondary),
              ),
              const SizedBox(height: BwSpace.s),
              Text(
                '• Never shows a room when uncertain. Turn off or pause anytime.',
                style: BwType.body(p.fgSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(height: BwSpace.m),
        Semantics(
          checked: consentAccepted,
          label:
              'I agree to share my campus location only while sharing is turned on.',
          child: InkWell(
            borderRadius: BwRadius.cardBorder,
            onTap: busy ? null : () => onConsentChanged(!consentAccepted),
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
                  ExcludeSemantics(
                    child: Checkbox(
                      value: consentAccepted,
                      onChanged: busy
                          ? null
                          : (value) => onConsentChanged(value ?? false),
                    ),
                  ),
                  const SizedBox(width: BwSpace.s),
                  Expanded(
                    child: Text(
                      'I agree to share my campus location only while sharing is turned on.',
                      style: BwType.bodyStrong(p.fg),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (errorMessage != null) ...[
          const SizedBox(height: BwSpace.m),
          Semantics(
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.all(BwSpace.m),
              decoration: BoxDecoration(
                color: p.secondaryBg,
                borderRadius: BwRadius.controlBorder,
              ),
              child: Text(errorMessage!, style: BwType.body(p.fg)),
            ),
          ),
        ],
        const SizedBox(height: BwSpace.l),
        BwButton(
          label: busy ? 'Please wait...' : 'Allow & finish',
          onPressed: (consentAccepted && !busy) ? onGrant : null,
        ),
        const SizedBox(height: BwSpace.s),
        BwButton(
          label: 'Skip for now',
          variant: BwButtonVariant.secondary,
          onPressed: (consentAccepted && !busy) ? onSkip : null,
        ),
      ],
    );
  }
}
