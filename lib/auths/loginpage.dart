// lib/auths/loginpage.dart

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'google_sign_in_service.dart';

import 'package:flood_nav/auths/register.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  static const Color navy = Color(0xFF0B1F4D);
  static const Color blue = Color(0xFF1687FF);
  static const Color cyan = Color(0xFF37B9F6);
  static const Color pageBackground = Color(0xFFF4F7FB);
  static const Color textColor = Color(0xFF172033);
  static const Color mutedColor = Color(0xFF697386);

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();

  bool _obscure = true;
  bool _busy = false;
  bool _rememberMe = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  // ============================================================
  // SIGN IN
  // ============================================================

  Future<void> _signInWithGoogle() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await GoogleSignInService.signIn();
      // AuthGate handles navigation when Firebase emits the signed-in user.
    } on GoogleSignInException catch (e) {
      if (e.code != GoogleSignInExceptionCode.canceled) {
        _showSnack(
          'Google sign-in could not finish. Please try again.',
          error: true,
        );
      }
    } on FirebaseAuthException catch (e) {
      if (e.code != 'popup-closed-by-user' &&
          e.code != 'cancelled-popup-request' &&
          e.code != 'web-context-canceled') {
        _showSnack(_mapFirebaseError(e.code), error: true);
      }
    } catch (_) {
      _showSnack(
        'Google sign-in could not finish. Please try again.',
        error: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _busy = true;
    });

    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _email.text.trim(),
        password: _password.text,
      );

      // AuthGate displays verification or home from the authentication stream.
    } on FirebaseAuthException catch (e) {
      _showSnack(_mapFirebaseError(e.code), error: true);
    } catch (e) {
      _showSnack('Unexpected error: $e', error: true);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // ============================================================
  // RESET PASSWORD
  // ============================================================

  Future<void> _resetPassword() async {
    final String email = _email.text.trim();

    if (email.isEmpty) {
      _showSnack('Enter your email address first.', error: true);
      return;
    }

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);

      _showSnack('Password reset email sent to $email.');
    } on FirebaseAuthException catch (e) {
      _showSnack(_mapFirebaseError(e.code), error: true);
    } catch (_) {
      _showSnack('Failed to send password reset email.', error: true);
    }
  }

  // ============================================================
  // SNACKBAR
  // ============================================================

  void _showSnack(String message, {bool error = false}) {
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);

    messenger.hideCurrentSnackBar();

    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? const Color(0xFFC62828) : navy,
        margin: const EdgeInsets.all(18),
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Row(
          children: [
            Icon(
              error
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_outline_rounded,
              color: Colors.white,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // FIREBASE ERROR MAPPING
  // ============================================================

  String _mapFirebaseError(String code) {
    switch (code) {
      case 'google-platform-unsupported':
        return 'Use Google sign-in in the web or Android app. You can still sign in here with email.';
      case 'popup-blocked':
        return 'Allow popups for this site, then try Google sign-in again.';
      case 'account-exists-with-different-credential':
        return 'Sign in using your existing account method for this email.';
      case 'operation-not-allowed':
      case 'unauthorized-domain':
        return 'Google sign-in is not configured for this app yet.';
      case 'missing-google-id-token':
        return 'Google could not verify your account. Please try again.';
      case 'invalid-email':
        return 'Invalid email format.';

      case 'user-not-found':
        return 'No account was found with this email.';

      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';

      case 'user-disabled':
        return 'This account has been disabled.';

      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';

      case 'network-request-failed':
        return 'Network error. Check your internet connection.';

      default:
        return 'Authentication error ($code).';
    }
  }

  // ============================================================
  // MAIN BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: isDark ? const Color(0xFF0F1420) : pageBackground,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final double width = constraints.maxWidth;

          // Desktop / Web
          if (width >= 1000) {
            return _DesktopLayout(
              isDark: isDark,
              loginForm: _buildLoginForm(
                context,
                isDark: isDark,
                compact: false,
                showBrand: false,
              ),
            );
          }

          // Tablet
          if (width >= 600) {
            return _TabletLayout(
              isDark: isDark,
              bottomInset: bottomInset,
              loginForm: _buildLoginForm(
                context,
                isDark: isDark,
                compact: false,
                showBrand: true,
              ),
            );
          }

          // Mobile
          return _MobileLayout(
            bottomInset: bottomInset,
            loginForm: _buildLoginForm(
              context,
              isDark: false,
              compact: true,
              showBrand: false,
            ),
          );
        },
      ),
    );
  }

  // ============================================================
  // LOGIN FORM
  // ============================================================

  Widget _buildLoginForm(
    BuildContext context, {
    required bool isDark,
    required bool compact,
    required bool showBrand,
  }) {
    final Color headingColor = isDark ? Colors.white : textColor;

    final Color secondaryText = isDark ? Colors.white60 : mutedColor;

    final Color fieldFill = isDark
        ? const Color(0xFF171E2C)
        : const Color(0xFFF8FAFD);

    final Color fieldBorder = isDark ? Colors.white12 : const Color(0xFFE4E9F1);

    return AutofillGroup(
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showBrand) ...[
              const _InlineBrand(),
              const SizedBox(height: 30),
            ],

            // Title
            Text(
              'Welcome back',
              style: TextStyle(
                color: headingColor,
                fontSize: compact ? 28 : 32,
                fontWeight: FontWeight.w800,
                height: 1.1,
                letterSpacing: -0.8,
              ),
            ),

            const SizedBox(height: 9),

            Text(
              'Sign in to monitor weather, flood conditions, and safer routes.',
              style: TextStyle(
                color: secondaryText,
                fontSize: compact ? 13.5 : 14.5,
                height: 1.55,
              ),
            ),

            SizedBox(height: compact ? 25 : 29),

            // Email
            _PremiumTextField(
              controller: _email,
              label: 'Email address',
              hint: 'name@example.com',
              icon: Icons.alternate_email_rounded,
              fillColor: fieldFill,
              borderColor: fieldBorder,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [
                AutofillHints.username,
                AutofillHints.email,
              ],
              validator: (value) {
                final String text = value?.trim() ?? '';

                if (text.isEmpty) {
                  return 'Email is required.';
                }

                if (!text.contains('@') || !text.contains('.')) {
                  return 'Enter a valid email address.';
                }

                return null;
              },
            ),

            const SizedBox(height: 16),

            // Password
            _PremiumTextField(
              controller: _password,
              label: 'Password',
              hint: 'Enter your password',
              icon: Icons.lock_outline_rounded,
              fillColor: fieldFill,
              borderColor: fieldBorder,
              obscureText: _obscure,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              suffix: IconButton(
                tooltip: _obscure ? 'Show password' : 'Hide password',
                onPressed: _busy
                    ? null
                    : () {
                        setState(() {
                          _obscure = !_obscure;
                        });
                      },
                icon: Icon(
                  _obscure
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                  color: isDark ? Colors.white54 : mutedColor,
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Password is required.';
                }

                return null;
              },
              onFieldSubmitted: (_) {
                if (!_busy) {
                  _signIn();
                }
              },
            ),

            const SizedBox(height: 12),

            // Remember / Forgot password
            Row(
              children: [
                SizedBox(
                  width: 32,
                  height: 32,
                  child: Checkbox(
                    value: _rememberMe,
                    activeColor: blue,
                    onChanged: _busy
                        ? null
                        : (value) {
                            setState(() {
                              _rememberMe = value ?? false;
                            });
                          },
                    side: BorderSide(color: fieldBorder, width: 1.4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),

                const SizedBox(width: 4),

                Expanded(
                  child: Text(
                    'Remember me',
                    style: TextStyle(color: secondaryText, fontSize: 13),
                  ),
                ),

                TextButton(
                  onPressed: _busy ? null : _resetPassword,
                  style: TextButton.styleFrom(
                    foregroundColor: blue,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                  ),
                  child: const Text(
                    'Forgot password?',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),

            SizedBox(height: compact ? 17 : 21),

            // Sign in
            SizedBox(
              width: double.infinity,
              height: 56,
              child: FilledButton(
                onPressed: _busy ? null : _signIn,
                style: FilledButton.styleFrom(
                  backgroundColor: navy,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: navy.withOpacity(0.55),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: _busy
                      ? const SizedBox(
                          key: ValueKey('loader'),
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        )
                      : const Row(
                          key: ValueKey('button'),
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Sign In',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(width: 8),
                            Icon(Icons.arrow_forward_rounded, size: 19),
                          ],
                        ),
                ),
              ),
            ),

            SizedBox(height: compact ? 22 : 26),

            _OrDivider(isDark: isDark),

            SizedBox(height: compact ? 18 : 20),

            _SocialButton(
              icon: Icons.g_mobiledata_rounded,
              label: 'Continue with Google',
              isDark: isDark,
              onTap: _busy ? null : _signInWithGoogle,
            ),

            SizedBox(height: compact ? 20 : 24),

            // Create account
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  "Don't have an account?",
                  style: TextStyle(color: secondaryText, fontSize: 13.5),
                ),

                TextButton(
                  onPressed: _busy
                      ? null
                      : () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const RegisterPage(),
                            ),
                          );
                        },
                  child: Text(
                    'Create account',
                    style: TextStyle(
                      color: isDark ? cyan : navy,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            // Security info
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  color: secondaryText,
                  size: 15,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Your account helps personalize safety alerts for your area.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: secondaryText,
                      fontSize: 11.2,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// DESKTOP LAYOUT
// ============================================================

class _DesktopLayout extends StatelessWidget {
  final bool isDark;
  final Widget loginForm;

  const _DesktopLayout({required this.isDark, required this.loginForm});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(flex: 11, child: _DesktopHero()),

        Expanded(
          flex: 9,
          child: Container(
            color: isDark ? const Color(0xFF0F1420) : const Color(0xFFF6F8FC),
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 46,
                    vertical: 38,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: _AuthCard(
                      isDark: isDark,
                      padding: const EdgeInsets.fromLTRB(35, 35, 35, 29),
                      child: loginForm,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================
// DESKTOP HERO
// ============================================================

class _DesktopHero extends StatelessWidget {
  const _DesktopHero();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool shortHeight = constraints.maxHeight < 800;

        return ClipRect(
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF071A42),
                  Color(0xFF0B3474),
                  Color(0xFF0D65AE),
                ],
                stops: [0, 0.55, 1],
              ),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(painter: _HeroGridPainter()),
                ),

                // Upper glow
                Positioned(
                  top: -190,
                  left: -170,
                  child: Container(
                    width: 440,
                    height: 440,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.06),
                    ),
                  ),
                ),

                // Bottom glow
                Positioned(
                  right: -170,
                  bottom: -180,
                  child: Container(
                    width: 440,
                    height: 440,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF38A8FF).withOpacity(0.13),
                    ),
                  ),
                ),

                // Route watermark
                Positioned(
                  right: 35,
                  top: constraints.maxHeight * 0.35,
                  child: Icon(
                    Icons.route_rounded,
                    size: 220,
                    color: Colors.white.withOpacity(0.022),
                  ),
                ),

                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(54, 38, 54, 42),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header
                        Row(
                          children: [
                            const _HeroLogo(),

                            // FloodNav text removed
                            const Spacer(),

                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(30),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.13),
                                ),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _PulsingStatusDot(),
                                  SizedBox(width: 8),
                                  Text(
                                    'SYSTEM ONLINE',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        SizedBox(height: shortHeight ? 30 : 46),

                        // Badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.16),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.shield_outlined,
                                color: Color(0xFF81E77B),
                                size: 16,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'COMMUNITY SAFETY PLATFORM',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 22),

                        Text(
                          'Know the road.\nMove with confidence.',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: shortHeight ? 37 : 44,
                            height: 1.07,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.5,
                          ),
                        ),

                        const SizedBox(height: 18),

                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 580),
                          child: const Text(
                            'Real-time weather, flood monitoring, and safer route guidance '
                            'to help communities make smarter decisions before and during '
                            'severe weather.',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 15,
                              height: 1.6,
                            ),
                          ),
                        ),

                        const SizedBox(height: 25),

                        const Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _EnhancedFeatureChip(
                              icon: Icons.cloud_outlined,
                              label: 'Weather',
                            ),
                            _EnhancedFeatureChip(
                              icon: Icons.water_drop_outlined,
                              label: 'Flood Monitoring',
                            ),
                            _EnhancedFeatureChip(
                              icon: Icons.alt_route_rounded,
                              label: 'Safe Routing',
                            ),
                          ],
                        ),

                        SizedBox(height: shortHeight ? 20 : 28),

                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 640),
                              child: _LiveMonitorCard(compact: shortHeight),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ============================================================
// LIVE COMMUNITY MONITOR
// ============================================================

class _LiveMonitorCard extends StatelessWidget {
  final bool compact;

  const _LiveMonitorCard({required this.compact});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 15 : 20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.075),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.13)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.09),
            blurRadius: 28,
            offset: const Offset(0, 15),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.09),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.radar_rounded,
                  color: Color(0xFF80E479),
                  size: 22,
                ),
              ),

              const SizedBox(width: 13),

              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Live Community Monitor',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Situational awareness at a glance',
                      style: TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                  ],
                ),
              ),

              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF5DDC72).withOpacity(0.13),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'LIVE',
                  style: TextStyle(
                    color: Color(0xFF8BF29C),
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ],
          ),

          SizedBox(height: compact ? 11 : 17),

          Container(
            width: double.infinity,
            height: compact ? 65 : 92,
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.08),
              borderRadius: BorderRadius.circular(18),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: CustomPaint(
                painter: _RoutePreviewPainter(),
                child: const Stack(
                  children: [
                    Positioned(
                      left: 25,
                      bottom: 19,
                      child: _MapPoint(color: Color(0xFF7AE887)),
                    ),
                    Positioned(
                      right: 27,
                      top: 19,
                      child: _MapPoint(color: Color(0xFF52B7FF)),
                    ),
                  ],
                ),
              ),
            ),
          ),

          SizedBox(height: compact ? 11 : 15),

          const Row(
            children: [
              Expanded(
                child: _HeroStatusItem(
                  icon: Icons.cloud_outlined,
                  title: 'Weather',
                  value: 'Monitored',
                ),
              ),
              SizedBox(width: 9),
              Expanded(
                child: _HeroStatusItem(
                  icon: Icons.water_outlined,
                  title: 'Flood Risk',
                  value: 'Updated',
                ),
              ),
              SizedBox(width: 9),
              Expanded(
                child: _HeroStatusItem(
                  icon: Icons.route_outlined,
                  title: 'Routes',
                  value: 'Checked',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================
// TABLET
// ============================================================

class _TabletLayout extends StatelessWidget {
  final bool isDark;
  final double bottomInset;
  final Widget loginForm;

  const _TabletLayout({
    required this.isDark,
    required this.bottomInset,
    required this.loginForm,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(
            color: isDark ? const Color(0xFF0F1420) : const Color(0xFFF4F7FB),
          ),
        ),

        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 255,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF071A42), Color(0xFF0D65AE)],
              ),
            ),
          ),
        ),

        SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(30, 110, 30, bottomInset + 40),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: _AuthCard(
                  isDark: isDark,
                  padding: const EdgeInsets.fromLTRB(36, 36, 36, 30),
                  child: loginForm,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================
// MOBILE FULL-SCREEN DESIGN
// ============================================================

class _MobileLayout extends StatelessWidget {
  final double bottomInset;
  final Widget loginForm;

  const _MobileLayout({required this.bottomInset, required this.loginForm});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          children: [
            // Full screen gradient
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF06183D),
                      Color(0xFF082D68),
                      Color(0xFF0B5196),
                      Color(0xFF1176B8),
                    ],
                    stops: [0, 0.38, 0.72, 1],
                  ),
                ),
              ),
            ),

            // Grid + route
            Positioned.fill(
              child: CustomPaint(painter: _MobileBackgroundPainter()),
            ),

            // Top-right glow
            Positioned(
              top: -130,
              right: -125,
              child: Container(
                width: 340,
                height: 340,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.045),
                ),
              ),
            ),

            // Left glow
            Positioned(
              top: 95,
              left: -120,
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF4FA6EC).withOpacity(0.10),
                ),
              ),
            ),

            // Decorative square
            Positioned(
              top: 62,
              right: 20,
              child: Transform.rotate(
                angle: 0.05,
                child: Container(
                  width: 150,
                  height: 145,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.032),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ),

            // Bottom glow
            Positioned(
              right: -190,
              bottom: -100,
              child: Container(
                width: 450,
                height: 450,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF47AEF4).withOpacity(0.13),
                ),
              ),
            ),

            // Content
            SafeArea(
              top: false,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.only(bottom: bottomInset + 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    children: [
                      const _MobileHero(),

                      Transform.translate(
                        offset: const Offset(0, -24),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          child: _AuthCard(
                            isDark: false,
                            padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
                            child: loginForm,
                          ),
                        ),
                      ),

                      Transform.translate(
                        offset: const Offset(0, -6),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 28),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF7DEA83),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  const Flexible(
                                    child: Text(
                                      'AGOOWATCH SAFETY NETWORK',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white60,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.1,
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 10),

                              const Text(
                                'Weather • Flood Monitoring • Safe Routing',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white54,
                                  fontSize: 10.5,
                                  letterSpacing: 0.15,
                                ),
                              ),

                              const SizedBox(height: 30),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ============================================================
// MOBILE HERO
// ============================================================

class _MobileHero extends StatelessWidget {
  const _MobileHero();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 290,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 52, 24, 28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 82,
              height: 82,
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Colors.white.withOpacity(0.8)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.22),
                    blurRadius: 26,
                    offset: const Offset(0, 12),
                  ),
                  BoxShadow(
                    color: const Color(0xFF39AFFF).withOpacity(0.12),
                    blurRadius: 30,
                    spreadRadius: 3,
                  ),
                ],
              ),
              child: Image.asset(
                'images/logo.png',
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) {
                  return const Icon(
                    Icons.route_rounded,
                    color: Color(0xFF0B1F4D),
                    size: 46,
                  );
                },
              ),
            ),

            const SizedBox(height: 15),

            const Text(
              'by AGOOWATCH',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.6,
              ),
            ),

            const SizedBox(height: 13),

            const Text(
              'Safer decisions. Smarter routes.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.15,
              ),
            ),

            const SizedBox(height: 17),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.09),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: Colors.white.withOpacity(0.18)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _PulsingStatusDot(),
                  SizedBox(width: 8),
                  Text(
                    'SYSTEM ONLINE',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.9,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// TABLET BRAND
// ============================================================

class _InlineBrand extends StatelessWidget {
  const _InlineBrand();

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;

    return Row(
      children: [
        const _HeroLogo(size: 64),

        const SizedBox(width: 14),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'by AGOOWATCH',
                style: TextStyle(
                  color: dark ? Colors.white : const Color(0xFF0B1F4D),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),

              const SizedBox(height: 4),

              Text(
                'Weather • Flood • Safe Routing',
                style: TextStyle(
                  color: dark ? Colors.white54 : const Color(0xFF697386),
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ============================================================
// AUTH CARD
// ============================================================

class _AuthCard extends StatelessWidget {
  final bool isDark;
  final EdgeInsets padding;
  final Widget child;

  const _AuthCard({
    required this.isDark,
    required this.padding,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF131B28) : Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: isDark ? Colors.white10 : const Color(0xFFE7EBF2),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.22 : 0.11),
            blurRadius: 36,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: child,
    );
  }
}

// ============================================================
// TEXT FIELD
// ============================================================

class _PremiumTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final Color fillColor;
  final Color borderColor;

  final TextInputAction? textInputAction;

  final TextInputType? keyboardType;

  final Iterable<String>? autofillHints;

  final bool obscureText;
  final Widget? suffix;

  final String? Function(String?)? validator;

  final ValueChanged<String>? onFieldSubmitted;

  const _PremiumTextField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    required this.fillColor,
    required this.borderColor,
    this.textInputAction,
    this.keyboardType,
    this.autofillHints,
    this.obscureText = false,
    this.suffix,
    this.validator,
    this.onFieldSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;

    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      textInputAction: textInputAction,
      keyboardType: keyboardType,
      autofillHints: autofillHints,
      validator: validator,
      onFieldSubmitted: onFieldSubmitted,
      style: TextStyle(
        color: dark ? Colors.white : const Color(0xFF172033),
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,

        hintStyle: TextStyle(
          color: dark ? Colors.white30 : const Color(0xFFA3ACBA),
        ),

        labelStyle: TextStyle(
          color: dark ? Colors.white60 : const Color(0xFF697386),
          fontWeight: FontWeight.w500,
        ),

        floatingLabelStyle: const TextStyle(
          color: Color(0xFF1687FF),
          fontWeight: FontWeight.w700,
        ),

        prefixIcon: Icon(icon, color: const Color(0xFF1687FF), size: 20),

        suffixIcon: suffix,

        filled: true,
        fillColor: fillColor,

        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),

        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: borderColor),
        ),

        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: borderColor),
        ),

        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFF1687FF), width: 1.6),
        ),

        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFD32F2F)),
        ),

        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFD32F2F), width: 1.5),
        ),
      ),
    );
  }
}

// ============================================================
// DIVIDER
// ============================================================

class _OrDivider extends StatelessWidget {
  final bool isDark;

  const _OrDivider({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final Color lineColor = isDark ? Colors.white12 : const Color(0xFFE6EAF0);

    final Color textColor = isDark ? Colors.white38 : const Color(0xFF8C96A8);

    return Row(
      children: [
        Expanded(child: Divider(color: lineColor)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            'or continue with',
            style: TextStyle(color: textColor, fontSize: 11.5),
          ),
        ),
        Expanded(child: Divider(color: lineColor)),
      ],
    );
  }
}

// ============================================================
// SOCIAL LOGIN BUTTON
// ============================================================

class _SocialButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool isDark;

  const _SocialButton({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final Color borderColor = isDark ? Colors.white12 : const Color(0xFFE3E8F0);

    final Color fillColor = isDark ? const Color(0xFF171E2C) : Colors.white;

    final Color foreground = isDark ? Colors.white : const Color(0xFF273043);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          height: 50,
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: foreground, size: 22),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  color: foreground,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// LOGO
// ============================================================

class _HeroLogo extends StatelessWidget {
  final double size;

  const _HeroLogo({this.size = 66});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.08),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.16),
            blurRadius: 20,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Image.asset(
        'images/logo.png',
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) {
          return Icon(
            Icons.route_rounded,
            color: const Color(0xFF0B1F4D),
            size: size * 0.55,
          );
        },
      ),
    );
  }
}

// ============================================================
// FEATURE CHIP
// ============================================================

class _EnhancedFeatureChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _EnhancedFeatureChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.075),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: const Color(0xFF8DD5FF)),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// HERO STATUS ITEM
// ============================================================

class _HeroStatusItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _HeroStatusItem({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: const Color(0xFF8DD5FF)),

          const SizedBox(width: 8),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white54, fontSize: 9.5),
                ),

                const SizedBox(height: 2),

                Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// MAP POINT
// ============================================================

class _MapPoint extends StatelessWidget {
  final Color color;

  const _MapPoint({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 13,
      height: 13,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [BoxShadow(color: color.withOpacity(0.60), blurRadius: 10)],
      ),
    );
  }
}

// ============================================================
// SYSTEM ONLINE DOT
// ============================================================

class _PulsingStatusDot extends StatefulWidget {
  const _PulsingStatusDot();

  @override
  State<_PulsingStatusDot> createState() => _PulsingStatusDotState();
}

class _PulsingStatusDotState extends State<_PulsingStatusDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF7DEA83),
            boxShadow: [
              BoxShadow(
                color: const Color(
                  0xFF7DEA83,
                ).withOpacity(0.25 + (_controller.value * 0.40)),
                blurRadius: 4 + (_controller.value * 8),
                spreadRadius: _controller.value * 2,
              ),
            ],
          ),
        );
      },
    );
  }
}

// ============================================================
// DESKTOP GRID PAINTER
// ============================================================

class _HeroGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = Colors.white.withOpacity(0.023)
      ..strokeWidth = 1;

    const double spacing = 58;

    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return false;
  }
}

// ============================================================
// ROUTE PREVIEW PAINTER
// ============================================================

class _RoutePreviewPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Small grid
    final Paint gridPaint = Paint()
      ..color = Colors.white.withOpacity(0.045)
      ..strokeWidth = 1;

    for (double x = 20; x < size.width; x += 55) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    for (double y = 18; y < size.height; y += 35) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Secondary road
    final Paint secondaryRoad = Paint()
      ..color = Colors.white.withOpacity(0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    final Path secondaryPath = Path()
      ..moveTo(size.width * 0.04, size.height * 0.34)
      ..quadraticBezierTo(
        size.width * 0.30,
        size.height * 0.14,
        size.width * 0.53,
        size.height * 0.50,
      )
      ..quadraticBezierTo(
        size.width * 0.73,
        size.height * 0.80,
        size.width * 0.96,
        size.height * 0.60,
      );

    canvas.drawPath(secondaryPath, secondaryRoad);

    // Main safe route
    final Path routePath = Path()
      ..moveTo(31, size.height - 25)
      ..cubicTo(
        size.width * 0.25,
        size.height * 0.78,
        size.width * 0.35,
        size.height * 0.20,
        size.width * 0.53,
        size.height * 0.46,
      )
      ..cubicTo(
        size.width * 0.67,
        size.height * 0.65,
        size.width * 0.78,
        size.height * 0.20,
        size.width - 34,
        25,
      );

    final Paint glowPaint = Paint()
      ..color = const Color(0xFF61C5FF).withOpacity(0.18)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 11;

    canvas.drawPath(routePath, glowPaint);

    final Paint routePaint = Paint()
      ..color = const Color(0xFF61C5FF)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4;

    canvas.drawPath(routePath, routePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return false;
  }
}

// ============================================================
// MOBILE BACKGROUND PAINTER
// ============================================================

class _MobileBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Very subtle background grid
    final Paint gridPaint = Paint()
      ..color = Colors.white.withOpacity(0.018)
      ..strokeWidth = 1;

    const double spacing = 58;

    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Decorative route
    final Path routePath = Path();

    routePath.moveTo(-20, size.height * 0.60);

    routePath.cubicTo(
      size.width * 0.22,
      size.height * 0.52,
      size.width * 0.26,
      size.height * 0.72,
      size.width * 0.52,
      size.height * 0.66,
    );

    routePath.cubicTo(
      size.width * 0.75,
      size.height * 0.60,
      size.width * 0.76,
      size.height * 0.80,
      size.width + 30,
      size.height * 0.72,
    );

    // Route glow
    final Paint routeGlow = Paint()
      ..color = const Color(0xFF58BFFF).withOpacity(0.04)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(routePath, routeGlow);

    // Route line
    final Paint routePaint = Paint()
      ..color = Colors.white.withOpacity(0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(routePath, routePaint);

    // Additional road
    final Path secondRoute = Path();

    secondRoute.moveTo(size.width * 0.10, size.height * 0.93);

    secondRoute.cubicTo(
      size.width * 0.30,
      size.height * 0.82,
      size.width * 0.65,
      size.height * 0.96,
      size.width * 1.08,
      size.height * 0.83,
    );

    final Paint secondPaint = Paint()
      ..color = Colors.white.withOpacity(0.025)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(secondRoute, secondPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return false;
  }
}
