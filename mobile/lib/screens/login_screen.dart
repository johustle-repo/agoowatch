import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/api_client.dart';
import '../data/app_store.dart';
import '../widgets/common.dart';
import '../widgets/graphics.dart';

/// Opens the full-screen sign-in page. Completes with true after signing in.
Future<bool> openLogin(BuildContext context) async =>
    await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const LoginScreen())) ??
    false;

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false, _hidden = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final store = StoreScope.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await store.login(_email.text.trim(), _password.text);
      TextInput.finishAutofillContext();
      if (mounted) Navigator.pop(context, true);
      return;
    } on ApiException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Something went wrong. Try again.';
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final width = MediaQuery.sizeOf(context).width;
    // The whole scene is visible on phones; tablets crop it instead of filling the page.
    final scene = (width * 300 / 640).clamp(0.0, 300.0);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Stack(
          children: [
            SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    color: sky,
                    padding: EdgeInsets.only(top: top + 8),
                    height: top + 8 + scene,
                    child: const Scene('normal'),
                  ),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
                        child: _fields(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: top + 8,
              left: 12,
              child: IconButton.filled(
                tooltip: 'Back',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: navy,
                  minimumSize: const Size(48, 48),
                ),
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fields(BuildContext context) => Form(
    key: _form,
    child: AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Image.asset(
                'assets/logo.png',
                width: 60,
                height: 60,
                semanticLabel: 'AgooWatch',
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Text(
                  'Staff sign in',
                  style: TextStyle(
                    color: navy,
                    fontSize: 28,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'For responders and administrators. Everyone else can use AgooWatch without an account.',
            style: TextStyle(fontSize: 15, height: 1.45, color: slate),
          ),
          const SizedBox(height: 26),
          _label('Email'),
          TextFormField(
            controller: _email,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.username],
            autocorrect: false,
            validator: (value) => (value ?? '').trim().contains('@')
                ? null
                : 'Enter your email address.',
            decoration: _box('name@example.com', Icons.mail_outline),
          ),
          const SizedBox(height: 18),
          _label('Password'),
          TextFormField(
            controller: _password,
            enabled: !_busy,
            obscureText: _hidden,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            onFieldSubmitted: (_) => _signIn(),
            validator: (value) =>
                (value ?? '').isEmpty ? 'Enter your password.' : null,
            decoration: _box('Your password', Icons.lock_outline).copyWith(
              suffixIcon: IconButton(
                tooltip: _hidden ? 'Show password' : 'Hide password',
                onPressed: () => setState(() => _hidden = !_hidden),
                icon: Icon(
                  _hidden
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 18),
            Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Color(0xFFB91C1C)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Color(0xFF7F1D1D)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 26),
          FilledButton(
            style: bigButton,
            onPressed: _busy ? null : _signIn,
            child: _busy
                ? const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                      SizedBox(width: 12),
                      Text('Signing in…'),
                    ],
                  )
                : const Text('Sign in'),
          ),
          const SizedBox(height: 20),
          const Text(
            'Forgot your password or need an account?\nAsk your AgooWatch administrator.',
            textAlign: TextAlign.center,
            style: TextStyle(height: 1.45, color: slate),
          ),
        ],
      ),
    ),
  );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    // The field already announces this name.
    child: ExcludeSemantics(
      child: Text(
        text,
        style: const TextStyle(color: navy, fontWeight: FontWeight.w700),
      ),
    ),
  );

  InputDecoration _box(String hint, IconData icon) {
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: width),
    );
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF64748B)),
      prefixIcon: Icon(icon, color: slate),
      filled: true,
      fillColor: mist,
      contentPadding: const EdgeInsets.symmetric(vertical: 17),
      border: border(const Color(0xFF7B8FA0), 1),
      enabledBorder: border(const Color(0xFF7B8FA0), 1),
      focusedBorder: border(brand, 2),
    );
  }
}
