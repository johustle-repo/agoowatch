// lib/auths/loginpage.dart — email/password sign-in (keyboard-aware)
import 'package:flood_nav/auths/register.dart';
import 'package:flood_nav/auths/verify-email.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
      final user = cred.user;
      if (user != null && !user.emailVerified && mounted) {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VerifyEmailPage()));
      }
    } on FirebaseAuthException catch (e) {
      _snack(_mapCode(e.code), error: true);
    } catch (e) {
      _snack('Unexpected error: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty) return _snack('Enter your email first.', error: true);
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      _snack('Password reset email sent to $email.');
    } on FirebaseAuthException catch (e) {
      _snack(_mapCode(e.code), error: true);
    } catch (e) {
      _snack('Failed to send reset email: $e', error: true);
    }
  }

  void _snack(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg), backgroundColor: error ? Colors.red : null));
  }

  String _mapCode(String code) {
    switch (code) {
      case 'invalid-email': return 'Invalid email format.';
      case 'user-not-found': return 'No account found with that email.';
      case 'wrong-password': return 'Incorrect password.';
      case 'user-disabled': return 'This account is disabled.';
      case 'too-many-requests': return 'Too many attempts. Try again later.';
      case 'network-request-failed': return 'Network error. Check your connection.';
      default: return 'Auth error ($code).';
    }
  }

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF0D1D50);
    final insets = MediaQuery.of(context).viewInsets; // keyboard height

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: const Color(0xFFF7F9FC),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Make it scroll when keyboard shows; still fills height when closed.
            return SingleChildScrollView(
              padding: EdgeInsets.only(left: 18, right: 18, bottom: insets.bottom + 24, top: 18),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight - 18 /*top*/),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const _BrandHeader(),
                        const SizedBox(height: 16),
                        Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: const BorderSide(color: Color(0x11000000)),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: AutofillGroup(
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TextFormField(
                                      controller: _email,
                                      textInputAction: TextInputAction.next,
                                      keyboardType: TextInputType.emailAddress,
                                      autofillHints: const [AutofillHints.username, AutofillHints.email],
                                      decoration: const InputDecoration(labelText: 'Email'),
                                      validator: (v) => (v == null || v.trim().isEmpty)
                                          ? 'Email is required.'
                                          : (!v.contains('@') ? 'Enter a valid email.' : null),
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _password,
                                      obscureText: _obscure,
                                      textInputAction: TextInputAction.done,
                                      onFieldSubmitted: (_) => _busy ? null : _signIn(),
                                      autofillHints: const [AutofillHints.password],
                                      decoration: InputDecoration(
                                        labelText: 'Password',
                                        suffixIcon: IconButton(
                                          onPressed: () => setState(() => _obscure = !_obscure),
                                          icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                                        ),
                                      ),
                                      validator: (v) => (v == null || v.isEmpty) ? 'Password is required.' : null,
                                    ),
                                    const SizedBox(height: 16),
                                    SizedBox(
                                      width: double.infinity,
                                      child: FilledButton(
                                        onPressed: _busy ? null : _signIn,
                                        style: FilledButton.styleFrom(backgroundColor: navy),
                                        child: _busy
                                            ? const SizedBox(height: 20, width: 20,
                                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                            : const Text('Sign in'),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        TextButton(onPressed: _busy ? null : _resetPassword,
                                            child: const Text('Forgot password?')),
                                        const Spacer(),
                                        TextButton(
                                          onPressed: _busy
                                              ? null
                                              : () => Navigator.of(context).push(
                                            MaterialPageRoute(builder: (_) => const RegisterPage()),
                                          ),
                                          child: const Text('Create account'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'By signing in you agree to receive safety alerts related to your area.',
                          style: TextStyle(fontSize: 12, color: Colors.black54),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    // Keep this non-scrollable; let the outer SingleChildScrollView handle scroll.
    return Column(
      children: [
        SizedBox(
          height: 160, // a bit smaller to reduce overflow risk on short screens
          child: Image.asset(
            'images/logo.png',
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) =>
            const Icon(Icons.location_on, size: 96, color: Color(0xFF0D1D50)),
          ),
        ),
        const SizedBox(height: 6),
        const Text('Weather • Flood Monitoring • Safe Routing',
            style: TextStyle(color: Colors.black54)),
      ],
    );
  }
}
