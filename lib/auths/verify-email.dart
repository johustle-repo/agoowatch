// lib/verify_email.dart — polished, branded verification screen
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../screens/home-screen.dart';

const kNavy = Color(0xFF0D1D50);
const kBg = Color(0xFFF7F9FC);

class VerifyEmailPage extends StatefulWidget {
  const VerifyEmailPage({super.key});

  @override
  State<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends State<VerifyEmailPage> {
  final _auth = FirebaseAuth.instance;
  bool _busy = false;
  bool _canResend = true;
  int _cooldown = 0; // seconds left
  Timer? _cooldownTimer;
  @override
  void initState() {
    super.initState();
    _maybeSendOnLoad();
  }

  Future<void> _maybeSendOnLoad() async {
    final user = _auth.currentUser;
    if (user == null) return;
    await user.reload();
    if (!user.emailVerified) {
      // Fire once on first load to nudge the user
      _sendVerificationEmail(initial: true);
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }

  Future<void> _sendVerificationEmail({bool initial = false}) async {
    final user = _auth.currentUser;
    if (user == null) return;
    if (!_canResend) return;
    try {
      setState(() {
        _busy = true;
        _canResend = false;
        _cooldown = 60; // 60s cooldown
      });
      await user.sendEmailVerification();
      if (!initial && mounted) {
        _showSnack('Verification email sent to ${user.email}.');
      }
      _startCooldown();
    } on FirebaseAuthException catch (e) {
      _showSnack(_mapCode(e.code), isError: true);
      setState(() => _canResend = true);
    } catch (e) {
      _showSnack('Failed to send email: $e', isError: true);
      setState(() => _canResend = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_cooldown <= 1) {
        t.cancel();
        setState(() {
          _cooldown = 0;
          _canResend = true;
        });
      } else {
        setState(() => _cooldown -= 1);
      }
    });
  }

  Future<void> _checkVerified() async {
    setState(() => _busy = true);
    try {
      await _auth.currentUser?.reload();
      final verified = _auth.currentUser?.emailVerified ?? false;
      if (verified) {
        if (!mounted) return;
        _showSnack('Email verified. Welcome!');
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const HomePage()),
              (route) => false,
        );
      } else {
        _showSnack('Not verified yet. Check your inbox (and spam).', isError: true);
      }
    } catch (e) {
      _showSnack('Error checking verification: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: isError ? Colors.red : null),
    );
  }

  String _mapCode(String code) {
    switch (code) {
      case 'too-many-requests':
        return 'Too many requests. Please wait and try again.';
      case 'network-request-failed':
        return 'Network error. Check your connection.';
      default:
        return 'Auth error ($code).';
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;
    final email = user?.email ?? 'your email';
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(title: const Text('Verify your email')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _BrandHeader(),
                const SizedBox(height: 16),
                // Card container
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(color: Color(0x11000000)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Icon circle
                        Container(
                          width: 72,
                          height: 72,
                          decoration: const BoxDecoration(
                            color: Color(0xFFE8EFFD),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.mark_email_read_outlined, size: 34, color: kNavy),
                        ),
                        const SizedBox(height: 14),
                        Text('We sent a verification link to:',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text(email,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 12),
                        const Text(
                          'Open your inbox and tap the link. Once done, press the button below. If you don\'t see it, check spam or resend.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 18),
                        // Buttons
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: _busy ? null : _checkVerified,
                                style: FilledButton.styleFrom(backgroundColor: kNavy, padding: const EdgeInsets.symmetric(vertical: 14)),
                                icon: const Icon(Icons.verified_outlined),
                                label: _busy
                                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                    : const Text("I've verified. Continue"),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: (!_canResend || _busy) ? null : () => _sendVerificationEmail(),
                                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                                icon: const Icon(Icons.send_outlined),
                                label: Text(_canResend ? 'Resend' : 'Resend in ${_cooldown}s'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _busy ? null : () async { await _auth.signOut(); },
                          child: const Text('Sign out'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: const [
        SizedBox(
          height: 90,
          child: Image(
            image: AssetImage('assets/branding/floodnav_logo.png'),
            fit: BoxFit.contain,
          ),
        ),
        SizedBox(height: 8),
        Text('FloodNav', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: kNavy)),
        SizedBox(height: 4),
        Text('Weather • Flood Monitoring • Safe Routing', style: TextStyle(color: Colors.black54)),
      ],
    );
  }
}
