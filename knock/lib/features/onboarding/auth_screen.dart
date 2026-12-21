import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Demo sign-in screen. No network call and no verification step: tapping
/// "Sign in" opens the app directly with a local demo session.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({
    super.key,
    required this.onAuthenticated,
  });

  final VoidCallback onAuthenticated;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _emailController = TextEditingController(text: 'demo@woxsen.edu.in');
  final _passwordController = TextEditingController(text: 'demo1234');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final email = _emailController.text.trim().toLowerCase();
    if (!isValidWoxsenEmail(email)) {
      setState(() => _error = 'Enter a valid faculty email address (@woxsen.edu.in).');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    final store = ref.read(preferencesStoreProvider);
    await ref.read(appPrefsProvider.notifier).setProfileEmail(email);
    await store.setDemoSignedIn(true);
    await ref.read(professorProvider.notifier).refresh();
    if (!mounted) return;
    widget.onAuthenticated();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Scaffold(
      backgroundColor: Colors.transparent,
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
                  const SizedBox(height: BwSpace.l),
                  Row(
                    children: [
                      const DoorMark(size: 36, progress: 0),
                      const SizedBox(width: BwSpace.s),
                      Text(
                        KnockBrand.appName,
                        style: BwType.wordmark(p.fg, size: 28, spacing: 1.5),
                      ),
                    ],
                  ),
                  const SizedBox(height: BwSpace.l),
                  Semantics(
                    header: true,
                    child: Text('Sign in', style: BwType.greeting(p.fg)),
                  ),
                  const SizedBox(height: BwSpace.s),
                  Text(
                    'Sign in with your email and password.',
                    style: BwType.lead(p.fgMuted),
                  ),
                  const SizedBox(height: BwSpace.l),
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Email', style: BwType.captionStrong(p.fgMuted)),
                        const SizedBox(height: BwSpace.s),
                        TextField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          autocorrect: false,
                          textInputAction: TextInputAction.next,
                          style: BwType.body(p.fg),
                          decoration: const InputDecoration(
                            hintText: 'name@woxsen.edu.in',
                          ),
                        ),
                        const SizedBox(height: BwSpace.m),
                        Text('Password', style: BwType.captionStrong(p.fgMuted)),
                        const SizedBox(height: BwSpace.s),
                        TextField(
                          controller: _passwordController,
                          obscureText: true,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _submit(),
                          style: BwType.body(p.fg),
                          decoration: const InputDecoration(
                            hintText: 'Any password',
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: BwSpace.m),
                    Semantics(
                      liveRegion: true,
                      child: GlassCard(
                        radius: BwRadius.control,
                        padding: const EdgeInsets.all(BwSpace.m),
                        child: Text(_error!, style: BwType.body(p.fg)),
                      ),
                    ),
                  ],
                  const SizedBox(height: BwSpace.l),
                  BwButton(
                    label: _busy ? 'Please wait...' : 'Sign in',
                    onPressed: _busy ? null : _submit,
                  ),
                  const SizedBox(height: BwSpace.s),
                  Text(
                    'Demo sign-in for testing. No account check.',
                    textAlign: TextAlign.center,
                    style: BwType.body(p.fgMuted),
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
