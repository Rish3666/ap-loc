import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/core.dart';

/// Email + Password sign-in / sign-up screen supporting any valid email,
/// plus an in-app 2-step 6-digit OTP password reset flow (no deep links).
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
  static const int _kCooldownSeconds = 60;

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _otpController = TextEditingController();
  bool _isSignUp = false;
  bool _verifyingSignUp = false;
  String _pendingEmail = '';
  bool _busy = false;
  int _resendCooldown = 0;
  Timer? _resendTimer;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _resendTimer?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendCooldown = _kCooldownSeconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldown <= 1) {
        timer.cancel();
        setState(() => _resendCooldown = 0);
      } else {
        setState(() => _resendCooldown -= 1);
      }
    });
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

    if (!isValidEmail(email)) {
      setState(() => _error = 'Enter a valid email address.');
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
          await ref.read(preferencesStoreProvider).setDemoSignedIn(false);
          await ref.read(appPrefsProvider.notifier).setProfileEmail(email);
          await ref
              .read(appPrefsProvider.notifier)
              .restoreProfileFromSupabase(client, fallbackEmail: email);
          await ref.read(professorProvider.notifier).refresh();
          if (!mounted) return;
          widget.onAuthenticated();
        } else {
          _otpController.clear();
          _startResendCooldown();
          setState(() {
            _busy = false;
            _pendingEmail = email;
            _verifyingSignUp = true;
            _error = null;
            _info = 'We sent a verification code to $email.';
          });
        }
      } else {
        await client.auth.signInWithPassword(
          email: email,
          password: password,
        );
        if (!mounted) return;
        await ref.read(preferencesStoreProvider).setDemoSignedIn(false);
        await ref.read(appPrefsProvider.notifier).setProfileEmail(email);
        await ref
            .read(appPrefsProvider.notifier)
            .restoreProfileFromSupabase(client, fallbackEmail: email);
        await ref.read(professorProvider.notifier).refresh();
        if (!mounted) return;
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

  Future<void> _verifySignUpCode() async {
    if (_busy) return;
    final client = ref.read(supabaseClientProvider);
    if (client == null) {
      setState(() => _error = 'Supabase is not initialized.');
      return;
    }

    final code = _otpController.text.trim();
    if (code.length < 6 || code.length > 8) {
      setState(() => _error = 'Enter the 6 to 8 digit verification code.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });

    try {
      await client.auth.verifyOTP(
        email: _pendingEmail,
        token: code,
        type: OtpType.signup,
      );
      if (!mounted) return;
      _resendTimer?.cancel();
      await ref.read(preferencesStoreProvider).setDemoSignedIn(false);
      await ref.read(appPrefsProvider.notifier).setProfileEmail(_pendingEmail);
      await ref
          .read(appPrefsProvider.notifier)
          .restoreProfileFromSupabase(client, fallbackEmail: _pendingEmail);
      await ref.read(professorProvider.notifier).refresh();
      if (!mounted) return;
      widget.onAuthenticated();
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message.isNotEmpty
            ? e.message
            : 'Invalid or expired code. Request a new code and try again.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not verify code. Check your connection and try again.';
      });
    }
  }

  Future<void> _resendSignUpCode() async {
    if (_busy || _resendCooldown > 0) return;
    final client = ref.read(supabaseClientProvider);
    if (client == null) {
      setState(() => _error = 'Supabase is not initialized.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });

    try {
      await client.auth.resend(
        type: OtpType.signup,
        email: _pendingEmail,
      );
      if (!mounted) return;
      _startResendCooldown();
      setState(() {
        _busy = false;
        _info = 'A new verification code was sent to $_pendingEmail.';
      });
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message.isNotEmpty
            ? e.message
            : 'Could not resend code. Please try again.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not resend code. Check your connection and try again.';
      });
    }
  }

  void _backToSignUpForm() {
    _resendTimer?.cancel();
    setState(() {
      _verifyingSignUp = false;
      _resendCooldown = 0;
      _busy = false;
      _error = null;
      _info = null;
    });
  }

  Future<void> _openForgotPassword() async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.bw.sheetBg,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BwRadius.sheetTopBorder,
      ),
      builder: (_) => _ForgotPasswordSheet(
        initialEmail: _emailController.text.trim(),
      ),
    );
    if (!mounted || result != true) return;

    final client = ref.read(supabaseClientProvider);
    if (client?.auth.currentSession != null) {
      widget.onAuthenticated();
    } else {
      setState(() {
        _error = null;
        _info = 'Password updated. Sign in with your new password.';
        _isSignUp = false;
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
                      _verifyingSignUp
                          ? 'Verify email'
                          : (_isSignUp ? 'Create account' : 'Sign in'),
                      style: BwType.greeting(p.fg),
                    ),
                  ),
                  const SizedBox(height: BwSpace.s),
                  Text(
                    _verifyingSignUp
                        ? 'Enter the code sent to $_pendingEmail.'
                        : (_isSignUp
                            ? 'Create an account with your email and password.'
                            : 'Sign in with your email and password.'),
                    style: BwType.lead(p.fgMuted),
                  ),
                  const SizedBox(height: BwSpace.l),
                  if (_verifyingSignUp) ...[
                    GlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Email', style: BwType.captionStrong(p.fgMuted)),
                          const SizedBox(height: BwSpace.xxs),
                          Text(
                            _pendingEmail,
                            style: BwType.monoMeta(p.fgSecondary),
                          ),
                          const SizedBox(height: BwSpace.m),
                          Text(
                            'Verification code',
                            style: BwType.captionStrong(p.fgMuted),
                          ),
                          const SizedBox(height: BwSpace.s),
                          TextField(
                            controller: _otpController,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _verifySignUpCode(),
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(8),
                            ],
                            style: BwType.monoMeta(p.fg).copyWith(fontSize: 18),
                            decoration: const InputDecoration(
                              hintText: '6 to 8 digit code',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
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
                              hintText: 'name@example.com',
                            ),
                          ),
                          const SizedBox(height: BwSpace.m),
                          Text(
                            'Password',
                            style: BwType.captionStrong(p.fgMuted),
                          ),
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
                    if (!_isSignUp)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _busy ? null : _openForgotPassword,
                          child: Text(
                            'Forgot password?',
                            style: BwType.captionStrong(p.fgMuted),
                          ),
                        ),
                      ),
                  ],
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
                  if (_verifyingSignUp) ...[
                    BwButton(
                      label: _busy ? 'Verifying...' : 'Verify account',
                      onPressed: _busy ? null : _verifySignUpCode,
                    ),
                    const SizedBox(height: BwSpace.s),
                    BwButton(
                      label: _resendCooldown > 0
                          ? 'Resend code (${_resendCooldown}s)'
                          : 'Resend code',
                      variant: BwButtonVariant.secondary,
                      onPressed: (_busy || _resendCooldown > 0)
                          ? null
                          : _resendSignUpCode,
                    ),
                    const SizedBox(height: BwSpace.s),
                    TextButton(
                      onPressed: _busy ? null : _backToSignUpForm,
                      child: Text(
                        'Back',
                        style: BwType.bodyStrong(p.fgMuted),
                      ),
                    ),
                  ] else ...[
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
                            : 'New here? Create an account',
                        style: BwType.bodyStrong(p.fgMuted),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ForgotPasswordSheet extends ConsumerStatefulWidget {
  const _ForgotPasswordSheet({required this.initialEmail});

  final String initialEmail;

  @override
  ConsumerState<_ForgotPasswordSheet> createState() =>
      _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends ConsumerState<_ForgotPasswordSheet> {
  static const int _kCooldownSeconds = 60;

  late final TextEditingController _emailController;
  final _codeController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  int _step = 0;
  bool _busy = false;
  int _cooldownRemaining = 0;
  Timer? _cooldownTimer;
  String? _error;
  String? _info;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailController.dispose();
    _codeController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _cooldownRemaining = _kCooldownSeconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownRemaining <= 1) {
        timer.cancel();
        setState(() => _cooldownRemaining = 0);
      } else {
        setState(() => _cooldownRemaining -= 1);
      }
    });
  }

  Future<void> _sendCode({required bool isResend}) async {
    if (_busy || (isResend && _cooldownRemaining > 0)) return;
    final client = ref.read(supabaseClientProvider);
    if (client == null) {
      setState(() => _error = 'Supabase is not initialized.');
      return;
    }

    final email = _emailController.text.trim().toLowerCase();
    if (!isValidEmail(email)) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });

    try {
      await client.auth.resetPasswordForEmail(email);
      if (!mounted) return;
      _startCooldown();
      setState(() {
        _busy = false;
        _step = 1;
        _info = isResend
            ? 'A new 6-digit code was sent to $email.'
            : 'We sent a 6-digit reset code to $email.';
      });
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
        _error = 'Could not send reset code. Check your connection and try again.';
      });
    }
  }

  Future<void> _updatePassword() async {
    if (_busy) return;
    final client = ref.read(supabaseClientProvider);
    if (client == null) {
      setState(() => _error = 'Supabase is not initialized.');
      return;
    }

    final email = _emailController.text.trim().toLowerCase();
    final code = _codeController.text.trim();
    final newPassword = _newPasswordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (!isValidEmail(email)) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }
    if (code.length != 6) {
      setState(() => _error = 'Enter the 6-digit code from your email.');
      return;
    }
    if (newPassword.length < 6) {
      setState(() => _error = 'Password must be at least 6 characters.');
      return;
    }
    if (newPassword != confirmPassword) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });

    try {
      await client.auth.verifyOTP(
        email: email,
        token: code,
        type: OtpType.recovery,
      );
      await client.auth.updateUser(
        UserAttributes(password: newPassword),
      );
      if (!mounted) return;
      await ref.read(preferencesStoreProvider).setDemoSignedIn(false);
      await ref.read(appPrefsProvider.notifier).setProfileEmail(email);
      await ref
          .read(appPrefsProvider.notifier)
          .restoreProfileFromSupabase(client, fallbackEmail: email);
      await ref.read(professorProvider.notifier).refresh();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message.isNotEmpty
            ? e.message
            : 'Invalid or expired code. Request a new code and try again.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not update password. Check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          BwSpace.l,
          BwSpace.s,
          BwSpace.l,
          BwSpace.l + bottomInset,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: BwSpace.m),
                decoration: BoxDecoration(
                  color: p.fgMuted,
                  borderRadius: BwRadius.pillBorder,
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      _step == 0 ? 'Reset password' : 'Enter reset code',
                      style: BwType.display(p.fg),
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'Close reset password sheet',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _busy ? null : () => Navigator.of(context).pop(false),
                    child: Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: p.glassFill,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.glassBorder, width: 1),
                      ),
                      child: Icon(Icons.close_rounded, color: p.fg, size: 18),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: BwSpace.s),
            Text(
              _step == 0
                  ? 'We will email you a 6-digit code to set a new password.'
                  : 'Enter the 6-digit code and choose a new password.',
              style: BwType.body(p.fgMuted),
            ),
            const SizedBox(height: BwSpace.m),
            GlassCard(
              radius: BwRadius.tile,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _step == 0
                    ? [
                        Text('Email', style: BwType.captionStrong(p.fgMuted)),
                        const SizedBox(height: BwSpace.s),
                        TextField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          autocorrect: false,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _sendCode(isResend: false),
                          style: BwType.body(p.fg),
                          decoration: const InputDecoration(
                            hintText: 'name@example.com',
                          ),
                        ),
                      ]
                    : [
                        Text(
                          '6-digit code',
                          style: BwType.captionStrong(p.fgMuted),
                        ),
                        const SizedBox(height: BwSpace.s),
                        TextField(
                          controller: _codeController,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          style: BwType.monoMeta(p.fg).copyWith(fontSize: 18),
                          decoration: const InputDecoration(
                            hintText: '000000',
                          ),
                        ),
                        const SizedBox(height: BwSpace.m),
                        Text(
                          'New password',
                          style: BwType.captionStrong(p.fgMuted),
                        ),
                        const SizedBox(height: BwSpace.s),
                        TextField(
                          controller: _newPasswordController,
                          obscureText: true,
                          textInputAction: TextInputAction.next,
                          style: BwType.body(p.fg),
                          decoration: const InputDecoration(
                            hintText: 'At least 6 characters',
                          ),
                        ),
                        const SizedBox(height: BwSpace.m),
                        Text(
                          'Confirm password',
                          style: BwType.captionStrong(p.fgMuted),
                        ),
                        const SizedBox(height: BwSpace.s),
                        TextField(
                          controller: _confirmPasswordController,
                          obscureText: true,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _updatePassword(),
                          style: BwType.body(p.fg),
                          decoration: const InputDecoration(
                            hintText: 'Re-enter new password',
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
            if (_step == 0)
              BwButton(
                label: _busy ? 'Sending...' : 'Send reset code',
                onPressed: _busy ? null : () => _sendCode(isResend: false),
              )
            else ...[
              BwButton(
                label: _busy ? 'Updating...' : 'Update password',
                onPressed: _busy ? null : _updatePassword,
              ),
              const SizedBox(height: BwSpace.s),
              BwButton(
                label: _cooldownRemaining > 0
                    ? 'Resend code (${_cooldownRemaining}s)'
                    : 'Resend code',
                variant: BwButtonVariant.secondary,
                onPressed: (_busy || _cooldownRemaining > 0)
                    ? null
                    : () => _sendCode(isResend: true),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
