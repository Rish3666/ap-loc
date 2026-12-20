import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/core.dart';

/// Email + Password sign-in / sign-up screen restricted to `@woxsen.edu.in`.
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
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSignUp = false;
  bool _busy = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final client = ref.read(supabaseClientProvider);
    if (client == null) {
      setState(() => _error = 'Supabase is not initialized.');
      return;
    }

    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;

    if (!isValidWoxsenEmail(email)) {
      setState(() => _error = 'Use your @woxsen.edu.in email address.');
      return;
    }
    if (password.length < 6) {
      setState(() => _error = 'Password must be at least 6 characters.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });

    try {
      if (_isSignUp) {
        final res = await client.auth.signUp(
          email: email,
          password: password,
        );
        if (!mounted) return;
        if (res.session != null) {
          await ref.read(professorProvider.notifier).refresh();
          widget.onAuthenticated();
        } else {
          setState(() {
            _busy = false;
            _info = 'Account created. Check your Woxsen email to verify, then sign in.';
            _isSignUp = false;
          });
        }
      } else {
        await client.auth.signInWithPassword(
          email: email,
          password: password,
        );
        if (!mounted) return;
        await ref.read(professorProvider.notifier).refresh();
        widget.onAuthenticated();
      }
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not reach Supabase. Check your connection and try again.';
      });
    }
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
                    child: Text(
                      _isSignUp ? 'Create account' : 'Sign in',
                      style: BwType.greeting(p.fg),
                    ),
                  ),
                  const SizedBox(height: BwSpace.s),
                  Text(
                    'Use your Woxsen faculty email (@woxsen.edu.in).',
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
                            hintText: 'At least 6 characters',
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
                  if (_info != null) ...[
                    const SizedBox(height: BwSpace.m),
                    GlassCard(
                      radius: BwRadius.control,
                      padding: const EdgeInsets.all(BwSpace.m),
                      child: Text(_info!, style: BwType.body(p.fgSecondary)),
                    ),
                  ],
                  const SizedBox(height: BwSpace.l),
                  BwButton(
                    label: _busy
                        ? 'Please wait...'
                        : (_isSignUp ? 'Create account' : 'Sign in'),
                    onPressed: _busy ? null : _submit,
                  ),
                  const SizedBox(height: BwSpace.s),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              _isSignUp = !_isSignUp;
                              _error = null;
                              _info = null;
                            }),
                    child: Text(
                      _isSignUp
                          ? 'Already have an account? Sign in'
                          : 'New here? Create a Woxsen account',
                      style: BwType.bodyStrong(p.fgMuted),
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
