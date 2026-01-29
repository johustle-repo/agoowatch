// lib/auths/register.dart — keyboard-aware Create Account
import 'package:flood_nav/auths/verify-email.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _obscureConfirm = true;
  bool _busy = false;

  @override
  void dispose() {
    _fullName.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final auth = FirebaseAuth.instance;
      final cred = await auth.createUserWithEmailAndPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
      final user = cred.user;
      if (user == null) throw Exception('User creation failed.');

      await user.updateDisplayName(_fullName.text.trim());

      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'fullName': _fullName.text.trim(),
        'email': _email.text.trim(),
        'photoURL': user.photoURL,
        'provider': 'password',
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await user.sendEmailVerification();

      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const VerifyEmailPage()),
            (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      _snack(_mapCode(e.code), error: true);
    } catch (e) {
      _snack('Unexpected error: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg), backgroundColor: error ? Colors.red : null));
  }

  String _mapCode(String code) {
    switch (code) {
      case 'email-already-in-use': return 'Email already in use.';
      case 'invalid-email': return 'Invalid email format.';
      case 'weak-password': return 'Password is too weak (min 6 chars).';
      case 'operation-not-allowed': return 'Email/password sign-up disabled in Firebase Auth.';
      case 'network-request-failed': return 'Network error. Check your connection.';
      default: return 'Auth error ($code).';
    }
  }

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF0D1D50);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(title: const Text('Create account')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(18, 18, 18, bottomInset + 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight - 18),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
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
                                      controller: _fullName,
                                      textCapitalization: TextCapitalization.words,
                                      textInputAction: TextInputAction.next,
                                      decoration: const InputDecoration(labelText: 'Full Name'),
                                      validator: (v) =>
                                      (v == null || v.trim().isEmpty) ? 'Full name is required.' : null,
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _email,
                                      keyboardType: TextInputType.emailAddress,
                                      textInputAction: TextInputAction.next,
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
                                      textInputAction: TextInputAction.next,
                                      autofillHints: const [AutofillHints.newPassword],
                                      decoration: InputDecoration(
                                        labelText: 'Password',
                                        suffixIcon: IconButton(
                                          onPressed: () => setState(() => _obscure = !_obscure),
                                          icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                                        ),
                                      ),
                                      validator: (v) => (v == null || v.length < 6)
                                          ? 'Min 6 characters.'
                                          : null,
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _confirm,
                                      obscureText: _obscureConfirm,
                                      textInputAction: TextInputAction.done,
                                      onFieldSubmitted: (_) => _busy ? null : _register(),
                                      decoration: InputDecoration(
                                        labelText: 'Confirm password',
                                        suffixIcon: IconButton(
                                          onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                                          icon: Icon(_obscureConfirm ? Icons.visibility_off : Icons.visibility),
                                        ),
                                      ),
                                      validator: (v) => (v == null || v.isEmpty)
                                          ? 'Please confirm your password.'
                                          : (v != _password.text ? 'Passwords do not match.' : null),
                                    ),
                                    const SizedBox(height: 16),
                                    SizedBox(
                                      width: double.infinity,
                                      child: FilledButton(
                                        onPressed: _busy ? null : _register,
                                        style: FilledButton.styleFrom(backgroundColor: navy),
                                        child: _busy
                                            ? const SizedBox(
                                            height: 20, width: 20,
                                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                            : const Text('Create account'),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      'A verification link will be emailed to you. Please verify before using FloodNav.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(fontSize: 12, color: Colors.black54),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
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
    // Keep this light so it won't collide with the keyboard on small screens
    return Column(
      children: [
        SizedBox(
          height: 160,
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
