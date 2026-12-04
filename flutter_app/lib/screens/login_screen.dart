import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../state/auth_provider.dart';
import '../state/theme_provider.dart';
import '../theme/app_palette.dart';

enum _AuthMode { login, signup, reset }

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  _AuthMode _mode = _AuthMode.login;
  bool _otpSent = false;
  bool _obscurePassword = true;
  String? _statusMsg;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _otpCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _switchMode(_AuthMode next) {
    setState(() {
      _mode = next;
      _otpSent = false;
      _statusMsg = null;
    });
  }

  Future<void> _loginWithPassword() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    if (!email.contains('@')) {
      setState(() => _statusMsg = 'Enter a valid email address.');
      return;
    }
    if (password.isEmpty) {
      setState(() => _statusMsg = 'Enter your password.');
      return;
    }
    try {
      await ref.read(authProvider.notifier).loginWithPassword(
            email: email,
            password: password,
          );
    } catch (e) {
      setState(() => _statusMsg = e.toString());
    }
  }

  Future<void> _sendOtp() async {
    final email = _emailCtrl.text.trim();
    if (!email.contains('@')) {
      setState(() => _statusMsg = 'Enter a valid email address.');
      return;
    }
    try {
      final devOtp = await ref.read(authProvider.notifier).requestOtp(
            email,
            purpose: _mode == _AuthMode.reset ? 'reset' : 'signup',
          );
      setState(() {
        _otpSent = true;
        _statusMsg = devOtp != null
            ? 'Verification OTP: $devOtp'
            : 'Verification code sent to $email.';
      });
    } catch (e) {
      setState(() => _statusMsg = e.toString());
    }
  }

  Future<void> _verifyOtpAndSetPassword() async {
    final password = _passwordCtrl.text;
    if (_otpCtrl.text.trim().length != 6) {
      setState(() => _statusMsg = 'Enter the 6-digit OTP sent to your email.');
      return;
    }
    if (password.length < 6) {
      setState(() => _statusMsg = 'Password must be at least 6 characters.');
      return;
    }
    try {
      await ref.read(authProvider.notifier).verifyOtp(
            email: _emailCtrl.text.trim(),
            otp: _otpCtrl.text.trim(),
            password: password,
            name: _mode == _AuthMode.signup ? _nameCtrl.text.trim() : null,
            phone: _mode == _AuthMode.signup ? _phoneCtrl.text.trim() : null,
          );
    } catch (e) {
      setState(() => _statusMsg = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final auth = ref.watch(authProvider);

    final isPasswordLogin = _mode == _AuthMode.login;
    final isReset = _mode == _AuthMode.reset;

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Toggle Theme',
            icon: Icon(p.brightness == Brightness.dark
                ? Icons.light_mode_rounded
                : Icons.dark_mode_rounded),
            onPressed: () => ref.read(themeProvider.notifier).toggle(),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: p.emerald,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(Icons.flight_takeoff_rounded,
                            color: p.emeraldOn, size: 26),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'TripChit',
                              style: TextStyle(
                                color: p.ink,
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                            Text(
                              'Squad Travel Pot & Chit Tracker',
                              style: TextStyle(color: p.muted, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  SegmentedButton<_AuthMode>(
                    segments: const [
                      ButtonSegment(
                        value: _AuthMode.login,
                        label: Text('Login'),
                      ),
                      ButtonSegment(
                        value: _AuthMode.signup,
                        label: Text('Sign Up (OTP)'),
                      ),
                    ],
                    selected: {isReset ? _AuthMode.login : _mode},
                    onSelectionChanged: (val) => _switchMode(val.first),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            isPasswordLogin
                                ? 'Welcome back'
                                : (isReset
                                    ? 'Set or Reset Password'
                                    : (_otpSent
                                        ? 'Verify OTP & Set Password'
                                        : 'Create Account with OTP')),
                            style: TextStyle(
                              color: p.ink,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isPasswordLogin
                                ? 'Sign in quickly with your email and password.'
                                : 'Verify your email once via OTP and set a password for future logins.',
                            style: TextStyle(color: p.muted, fontSize: 12.5),
                          ),
                          const SizedBox(height: 18),
                          TextField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            enabled: isPasswordLogin || !_otpSent,
                            decoration: const InputDecoration(
                              labelText: 'Email Address',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                          ),
                          if (isPasswordLogin) ...[
                            const SizedBox(height: 12),
                            TextField(
                              controller: _passwordCtrl,
                              obscureText: _obscurePassword,
                              onSubmitted: (_) => _loginWithPassword(),
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon: const Icon(Icons.lock_outline_rounded),
                                suffixIcon: IconButton(
                                  icon: Icon(_obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined),
                                  onPressed: () => setState(() =>
                                      _obscurePassword = !_obscurePassword),
                                ),
                              ),
                            ),
                          ] else if (_otpSent) ...[
                            const SizedBox(height: 12),
                            TextField(
                              controller: _otpCtrl,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              decoration: const InputDecoration(
                                labelText: '6-Digit Email OTP',
                                prefixIcon: Icon(Icons.pin_outlined),
                                counterText: '',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _passwordCtrl,
                              obscureText: _obscurePassword,
                              decoration: InputDecoration(
                                labelText: isReset
                                    ? 'New Password (min 6 chars)'
                                    : 'Create Password (min 6 chars)',
                                prefixIcon: const Icon(Icons.lock_outline_rounded),
                                suffixIcon: IconButton(
                                  icon: Icon(_obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined),
                                  onPressed: () => setState(() =>
                                      _obscurePassword = !_obscurePassword),
                                ),
                              ),
                            ),
                            if (!isReset) ...[
                              const SizedBox(height: 12),
                              TextField(
                                controller: _nameCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Your Name',
                                  prefixIcon: Icon(Icons.person_outline_rounded),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _phoneCtrl,
                                keyboardType: TextInputType.phone,
                                decoration: const InputDecoration(
                                  labelText: 'WhatsApp Phone (optional)',
                                  prefixIcon: Icon(Icons.phone_outlined),
                                ),
                              ),
                            ],
                          ],
                          if (_statusMsg != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _statusMsg!,
                              style: TextStyle(
                                color: auth.error != null ? p.danger : p.emerald,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: auth.loading
                                ? null
                                : (isPasswordLogin
                                    ? _loginWithPassword
                                    : (_otpSent
                                        ? _verifyOtpAndSetPassword
                                        : _sendOtp)),
                            child: Text(
                              auth.loading
                                  ? 'Please wait...'
                                  : (isPasswordLogin
                                      ? 'Sign In'
                                      : (_otpSent
                                          ? (isReset
                                              ? 'Reset Password & Sign In'
                                              : 'Verify & Create Account')
                                          : 'Send OTP')),
                            ),
                          ),
                          if (isPasswordLogin) ...[
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: auth.loading
                                  ? null
                                  : () => _switchMode(_AuthMode.reset),
                              child: const Text('Forgot / Set Password via OTP'),
                            ),
                          ] else ...[
                            if (_otpSent) ...[
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: auth.loading
                                    ? null
                                    : () => setState(() {
                                          _otpSent = false;
                                          _statusMsg = null;
                                        }),
                                child: const Text('Change email'),
                              ),
                            ],
                            if (isReset) ...[
                              const SizedBox(height: 4),
                              TextButton(
                                onPressed: auth.loading
                                    ? null
                                    : () => _switchMode(_AuthMode.login),
                                child: const Text('Back to Password Login'),
                              ),
                            ],
                          ],
                        ],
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
