import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../state/auth_provider.dart';
import '../state/theme_provider.dart';
import '../theme/app_palette.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  bool _otpSent = false;
  String? _statusMsg;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    final email = _emailCtrl.text.trim();
    if (!email.contains('@')) {
      setState(() => _statusMsg = 'Enter a valid email address.');
      return;
    }
    try {
      final devOtp = await ref.read(authProvider.notifier).requestOtp(email);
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

  Future<void> _verifyOtp() async {
    try {
      await ref.read(authProvider.notifier).verifyOtp(
            email: _emailCtrl.text.trim(),
            otp: _otpCtrl.text.trim(),
            name: _nameCtrl.text.trim(),
            phone: _phoneCtrl.text.trim(),
          );
    } catch (e) {
      setState(() => _statusMsg = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final auth = ref.watch(authProvider);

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
                  const SizedBox(height: 28),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _otpSent ? 'Verify Email OTP' : 'Sign in with Email',
                            style: TextStyle(
                              color: p.ink,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'We will send a 6-digit one-time code to your email.',
                            style: TextStyle(color: p.muted, fontSize: 12.5),
                          ),
                          const SizedBox(height: 18),
                          TextField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            enabled: !_otpSent,
                            decoration: const InputDecoration(
                              labelText: 'Email Address',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                          ),
                          if (_otpSent) ...[
                            const SizedBox(height: 12),
                            TextField(
                              controller: _otpCtrl,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              decoration: const InputDecoration(
                                labelText: '6-Digit OTP',
                                prefixIcon: Icon(Icons.pin_outlined),
                                counterText: '',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _nameCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Your Name (for new accounts)',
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
                                : (_otpSent ? _verifyOtp : _sendOtp),
                            child: Text(
                              auth.loading
                                  ? 'Please wait...'
                                  : (_otpSent ? 'Verify & Continue' : 'Send OTP'),
                            ),
                          ),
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
