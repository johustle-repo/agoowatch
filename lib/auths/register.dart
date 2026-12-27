// lib/auths/register.dart
//
// AGOOWATCH / FloodNav Premium Responsive Registration Page
//
// Desktop / Web:
//   - Registration form on the LEFT
//   - Branded safety / route-monitoring panel on the RIGHT
//
// Tablet:
//   - Premium centered registration card
//
// Mobile:
//   - Full-screen blue branded background
//   - Floating white registration card
//
// No additional packages required.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:flood_nav/auths/auth-gate.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  // ============================================================
  // COLORS
  // ============================================================

  static const Color navy = Color(0xFF0B1F4D);
  static const Color blue = Color(0xFF1687FF);
  static const Color cyan = Color(0xFF37B9F6);

  static const Color pageBackground = Color(0xFFF4F7FB);
  static const Color textColor = Color(0xFF172033);
  static const Color mutedColor = Color(0xFF697386);

  // ============================================================
  // FORM CONTROLLERS
  // ============================================================

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _fullName = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirm = TextEditingController();

  bool _obscure = true;
  bool _obscureConfirm = true;
  bool _busy = false;
  bool _agreedToTerms = false;

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _fullName.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();

    super.dispose();
  }

  // ============================================================
  // REGISTER
  // ============================================================

  Future<void> _register() async {
    if (_busy) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (!_agreedToTerms) {
      _showSnack('Please agree to the Terms & Conditions.', error: true);
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _busy = true;
    });

    try {
      final FirebaseAuth auth = FirebaseAuth.instance;

      final UserCredential credential = await auth
          .createUserWithEmailAndPassword(
            email: _email.text.trim(),
            password: _password.text,
          );

      final User? user = credential.user;

      if (user == null) {
        throw Exception('User creation failed.');
      }

      // Update display name
      await user.updateDisplayName(_fullName.text.trim());

      // Save user information to Firestore
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'fullName': _fullName.text.trim(),
        'email': _email.text.trim().toLowerCase(),
        'photoURL': user.photoURL,
        'provider': 'password',
        'role': 'user',
        'status': 'active',
        'emailVerified': false,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // Send email verification
      await user.sendEmailVerification();

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const AuthGate()),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      _showSnack(_mapFirebaseError(e.code), error: true);
    } on FirebaseException catch (e) {
      if (!mounted) return;

      _showSnack(
        e.code == 'permission-denied'
            ? 'Account created, but the profile could not be saved. Please contact support.'
            : 'Profile setup failed (${e.code}). Please try again.',
        error: true,
      );
    } catch (e) {
      if (!mounted) return;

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
  // SNACKBAR
  // ============================================================

  void _showSnack(String message, {bool error = false}) {
    if (!mounted) return;

    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    messenger.hideCurrentSnackBar();

    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? const Color(0xFFC62828) : navy,
        elevation: 4,
        margin: const EdgeInsets.all(18),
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
      case 'email-already-in-use':
        return 'Email already in use.';

      case 'invalid-email':
        return 'Invalid email format.';

      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';

      case 'operation-not-allowed':
        return 'Email/password registration is disabled.';

      case 'network-request-failed':
        return 'Network error. Check your internet connection.';

      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';

      default:
        return 'Authentication error ($code).';
    }
  }

  // ============================================================
  // PASSWORD STRENGTH
  // ============================================================

  double _getPasswordStrength(String password) {
    if (password.isEmpty) {
      return 0.0;
    }

    if (password.length < 6) {
      return 0.25;
    }

    if (password.length < 8) {
      return 0.50;
    }

    final bool hasLower = password.contains(RegExp(r'[a-z]'));

    final bool hasUpper = password.contains(RegExp(r'[A-Z]'));

    final bool hasNumber = password.contains(RegExp(r'[0-9]'));

    final bool hasSpecial = password.contains(
      RegExp(r'[!@#$%^&*(),.?":{}|<>]'),
    );

    int score = 0;

    if (hasLower) score++;
    if (hasUpper) score++;
    if (hasNumber) score++;
    if (hasSpecial) score++;

    final double value = 0.5 + ((score / 4) * 0.5);

    return value.clamp(0.0, 1.0);
  }

  String _getPasswordStrengthText(double strength) {
    if (strength < 0.35) {
      return 'Weak';
    }

    if (strength < 0.65) {
      return 'Fair';
    }

    if (strength < 0.85) {
      return 'Good';
    }

    return 'Strong';
  }

  Color _getPasswordStrengthColor(double strength) {
    if (strength < 0.35) {
      return Colors.red;
    }

    if (strength < 0.65) {
      return Colors.orange;
    }

    if (strength < 0.85) {
      return blue;
    }

    return Colors.green;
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

          // ====================================================
          // DESKTOP / WEB
          // ====================================================

          if (width >= 1000) {
            return _DesktopRegisterLayout(
              isDark: isDark,
              form: _buildRegistrationForm(
                context,
                isDark: isDark,
                compact: false,
                showBrand: false,
              ),
              onBack: _busy
                  ? null
                  : () {
                      Navigator.pop(context);
                    },
            );
          }

          // ====================================================
          // TABLET
          // ====================================================

          if (width >= 600) {
            return _TabletRegisterLayout(
              isDark: isDark,
              bottomInset: bottomInset,
              form: _buildRegistrationForm(
                context,
                isDark: isDark,
                compact: false,
                showBrand: true,
              ),
              onBack: _busy
                  ? null
                  : () {
                      Navigator.pop(context);
                    },
            );
          }

          // ====================================================
          // MOBILE
          // ====================================================

          return _MobileRegisterLayout(
            bottomInset: bottomInset,
            form: _buildRegistrationForm(
              context,
              isDark: false,
              compact: true,
              showBrand: false,
            ),
            onBack: _busy
                ? null
                : () {
                    Navigator.pop(context);
                  },
          );
        },
      ),
    );
  }

  // ============================================================
  // REGISTRATION FORM
  // ============================================================

  Widget _buildRegistrationForm(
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

    final double passwordStrength = _getPasswordStrength(_password.text);

    return AutofillGroup(
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ==================================================
            // TABLET BRAND
            // ==================================================
            if (showBrand) ...[
              const _InlineRegisterBrand(),
              const SizedBox(height: 28),
            ],

            // ==================================================
            // TITLE
            // ==================================================
            Text(
              'Create your account',
              style: TextStyle(
                color: headingColor,
                fontSize: compact ? 27 : 31,
                height: 1.1,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              'Get safety alerts, flood updates, and safer route guidance in one place.',
              style: TextStyle(
                color: secondaryText,
                fontSize: compact ? 13.2 : 14,
                height: 1.5,
              ),
            ),

            SizedBox(height: compact ? 22 : 26),

            // ==================================================
            // FULL NAME
            // ==================================================
            _RegisterTextField(
              controller: _fullName,
              label: 'Full name',
              hint: 'Enter your full name',
              icon: Icons.person_outline_rounded,
              fillColor: fieldFill,
              borderColor: fieldBorder,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Full name is required.';
                }

                return null;
              },
            ),

            const SizedBox(height: 14),

            // ==================================================
            // EMAIL
            // ==================================================
            _RegisterTextField(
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
                final String email = value?.trim() ?? '';

                if (email.isEmpty) {
                  return 'Email is required.';
                }

                final RegExp emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

                if (!emailRegex.hasMatch(email)) {
                  return 'Enter a valid email address.';
                }

                return null;
              },
            ),

            const SizedBox(height: 14),

            // ==================================================
            // PASSWORD
            // ==================================================
            _RegisterTextField(
              controller: _password,
              label: 'Password',
              hint: 'Create a password',
              icon: Icons.lock_outline_rounded,
              fillColor: fieldFill,
              borderColor: fieldBorder,
              obscureText: _obscure,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              onChanged: (_) {
                setState(() {});
              },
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

                if (value.length < 6) {
                  return 'Minimum 6 characters.';
                }

                return null;
              },
            ),

            // ==================================================
            // PASSWORD STRENGTH
            // ==================================================
            if (_password.text.isNotEmpty) ...[
              const SizedBox(height: 10),

              _PasswordStrength(
                strength: passwordStrength,
                label: _getPasswordStrengthText(passwordStrength),
                color: _getPasswordStrengthColor(passwordStrength),
                isDark: isDark,
              ),
            ],

            const SizedBox(height: 14),

            // ==================================================
            // CONFIRM PASSWORD
            // ==================================================
            _RegisterTextField(
              controller: _confirm,
              label: 'Confirm password',
              hint: 'Re-enter your password',
              icon: Icons.lock_reset_rounded,
              fillColor: fieldFill,
              borderColor: fieldBorder,
              obscureText: _obscureConfirm,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.newPassword],
              onFieldSubmitted: (_) {
                if (!_busy) {
                  _register();
                }
              },
              suffix: IconButton(
                tooltip: _obscureConfirm ? 'Show password' : 'Hide password',
                onPressed: _busy
                    ? null
                    : () {
                        setState(() {
                          _obscureConfirm = !_obscureConfirm;
                        });
                      },
                icon: Icon(
                  _obscureConfirm
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                  color: isDark ? Colors.white54 : mutedColor,
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please confirm your password.';
                }

                if (value != _password.text) {
                  return 'Passwords do not match.';
                }

                return null;
              },
            ),

            const SizedBox(height: 16),

            // ==================================================
            // TERMS
            // ==================================================
            _TermsCard(
              value: _agreedToTerms,
              isDark: isDark,
              onChanged: _busy
                  ? null
                  : (value) {
                      setState(() {
                        _agreedToTerms = value ?? false;
                      });
                    },
            ),

            SizedBox(height: compact ? 18 : 22),

            // ==================================================
            // CREATE ACCOUNT BUTTON
            // ==================================================
            SizedBox(
              width: double.infinity,
              height: 56,
              child: FilledButton(
                onPressed: _busy ? null : _register,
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
                              'Create Account',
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

            const SizedBox(height: 16),

            // ==================================================
            // VERIFICATION NOTICE
            // ==================================================
            _VerificationNotice(isDark: isDark),

            const SizedBox(height: 10),

            // ==================================================
            // SIGN IN
            // ==================================================
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Already have an account?',
                  style: TextStyle(color: secondaryText, fontSize: 12.8),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () {
                          Navigator.pop(context);
                        },
                  style: TextButton.styleFrom(
                    foregroundColor: isDark ? cyan : navy,
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                  ),
                  child: const Text(
                    'Sign in',
                    style: TextStyle(
                      fontSize: 12.8,
                      fontWeight: FontWeight.w800,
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

// =============================================================
// DESKTOP LAYOUT
// FORM ON LEFT
// =============================================================

class _DesktopRegisterLayout extends StatelessWidget {
  final bool isDark;
  final Widget form;
  final VoidCallback? onBack;

  const _DesktopRegisterLayout({
    required this.isDark,
    required this.form,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // ======================================================
        // LEFT - FORM
        // ======================================================
        Expanded(
          flex: 9,
          child: Container(
            color: isDark ? const Color(0xFF0F1420) : const Color(0xFFF6F8FC),
            child: SafeArea(
              child: Stack(
                children: [
                  Positioned(
                    top: 18,
                    left: 22,
                    child: _PremiumBackButton(
                      onPressed: onBack,
                      isDark: isDark,
                    ),
                  ),

                  Center(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(48, 70, 48, 40),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: _RegisterCard(
                          isDark: isDark,
                          padding: const EdgeInsets.fromLTRB(34, 32, 34, 28),
                          child: form,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // ======================================================
        // RIGHT - HERO
        // ======================================================
        const Expanded(flex: 11, child: _RegisterDesktopHero()),
      ],
    );
  }
}

// =============================================================
// DESKTOP RIGHT HERO
// =============================================================

class _RegisterDesktopHero extends StatelessWidget {
  const _RegisterDesktopHero();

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
                // Grid
                Positioned.fill(
                  child: CustomPaint(painter: _RegisterGridPainter()),
                ),

                // Top-right glow
                Positioned(
                  top: -180,
                  right: -170,
                  child: Container(
                    width: 440,
                    height: 440,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.055),
                    ),
                  ),
                ),

                // Bottom-left glow
                Positioned(
                  left: -190,
                  bottom: -190,
                  child: Container(
                    width: 470,
                    height: 470,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF38A8FF).withOpacity(0.12),
                    ),
                  ),
                ),

                // Decorative route watermark
                Positioned(
                  left: 30,
                  top: constraints.maxHeight * 0.40,
                  child: Icon(
                    Icons.route_rounded,
                    size: 230,
                    color: Colors.white.withOpacity(0.022),
                  ),
                ),

                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(54, 38, 54, 42),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // =======================================
                        // LOGO + STATUS
                        // =======================================
                        Row(
                          children: [
                            const _BrandLogo(),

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

                        SizedBox(height: shortHeight ? 34 : 55),

                        // =======================================
                        // BADGE
                        // =======================================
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

                        // =======================================
                        // HEADLINE
                        // =======================================
                        Text(
                          'Be ready before\nthe road changes.',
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
                            'Create your account to receive local weather information, flood alerts, and safer route guidance when road conditions change.',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 15,
                              height: 1.6,
                            ),
                          ),
                        ),

                        const SizedBox(height: 25),

                        // =======================================
                        // FEATURES
                        // =======================================
                        const Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _HeroFeatureChip(
                              icon: Icons.notifications_active_outlined,
                              label: 'Safety Alerts',
                            ),
                            _HeroFeatureChip(
                              icon: Icons.water_drop_outlined,
                              label: 'Flood Updates',
                            ),
                            _HeroFeatureChip(
                              icon: Icons.alt_route_rounded,
                              label: 'Route Guidance',
                            ),
                          ],
                        ),

                        SizedBox(height: shortHeight ? 20 : 30),

                        // =======================================
                        // MONITOR CARD
                        // =======================================
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 650),
                              child: _RegistrationMonitorCard(
                                compact: shortHeight,
                              ),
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

// =============================================================
// DESKTOP MONITORING CARD
// =============================================================

class _RegistrationMonitorCard extends StatelessWidget {
  final bool compact;

  const _RegistrationMonitorCard({required this.compact});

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
          // Header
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
                      'Safety Network',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Stay connected to local conditions',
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
                  'ACTIVE',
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

          // Route visual
          Container(
            width: double.infinity,
            height: compact ? 67 : 92,
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.08),
              borderRadius: BorderRadius.circular(18),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: CustomPaint(
                painter: _RegisterRoutePainter(),
                child: const Stack(
                  children: [
                    Positioned(
                      left: 26,
                      bottom: 18,
                      child: _RoutePoint(color: Color(0xFF7AE887)),
                    ),
                    Positioned(
                      right: 28,
                      top: 18,
                      child: _RoutePoint(color: Color(0xFF52B7FF)),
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
                child: _HeroStatusCard(
                  icon: Icons.notifications_none_rounded,
                  title: 'Alerts',
                  value: 'Enabled',
                ),
              ),
              SizedBox(width: 9),
              Expanded(
                child: _HeroStatusCard(
                  icon: Icons.water_outlined,
                  title: 'Flood Data',
                  value: 'Updated',
                ),
              ),
              SizedBox(width: 9),
              Expanded(
                child: _HeroStatusCard(
                  icon: Icons.route_outlined,
                  title: 'Routes',
                  value: 'Monitored',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================
// TABLET LAYOUT
// =============================================================

class _TabletRegisterLayout extends StatelessWidget {
  final bool isDark;
  final double bottomInset;
  final Widget form;
  final VoidCallback? onBack;

  const _TabletRegisterLayout({
    required this.isDark,
    required this.bottomInset,
    required this.form,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Background
        Positioned.fill(
          child: Container(
            color: isDark ? const Color(0xFF0F1420) : const Color(0xFFF4F7FB),
          ),
        ),

        // Blue upper section
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 275,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF071A42),
                  Color(0xFF0B3E83),
                  Color(0xFF0D65AE),
                ],
              ),
            ),
          ),
        ),

        Positioned.fill(
          child: CustomPaint(painter: _RegisterBackgroundPainter()),
        ),

        SafeArea(
          child: Stack(
            children: [
              Positioned(
                top: 12,
                left: 18,
                child: _PremiumBackButton(
                  onPressed: onBack,
                  isDark: false,
                  overBlue: true,
                ),
              ),

              SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(30, 100, 30, bottomInset + 40),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 550),
                    child: _RegisterCard(
                      isDark: isDark,
                      padding: const EdgeInsets.fromLTRB(36, 34, 36, 30),
                      child: form,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// =============================================================
// MOBILE LAYOUT
// FULL-SCREEN BLUE BACKGROUND
// =============================================================

class _MobileRegisterLayout extends StatelessWidget {
  final double bottomInset;
  final Widget form;
  final VoidCallback? onBack;

  const _MobileRegisterLayout({
    required this.bottomInset,
    required this.form,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          children: [
            // ==================================================
            // FULL SCREEN BACKGROUND
            // ==================================================
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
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

            Positioned.fill(
              child: CustomPaint(painter: _RegisterBackgroundPainter()),
            ),

            // Top-right glow
            Positioned(
              top: -120,
              right: -120,
              child: Container(
                width: 340,
                height: 340,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.045),
                ),
              ),
            ),

            // Left circle
            Positioned(
              top: 105,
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

            // Decorative glass square
            Positioned(
              top: 65,
              right: 20,
              child: Transform.rotate(
                angle: 0.05,
                child: Container(
                  width: 150,
                  height: 145,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.03),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),

            // Bottom glow
            Positioned(
              right: -190,
              bottom: -120,
              child: Container(
                width: 450,
                height: 450,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF47AEF4).withOpacity(0.13),
                ),
              ),
            ),

            // ==================================================
            // CONTENT
            // ==================================================
            SafeArea(
              top: false,
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.only(bottom: bottomInset + 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    children: [
                      _MobileRegisterHero(onBack: onBack),

                      Transform.translate(
                        offset: const Offset(0, -24),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          child: _RegisterCard(
                            isDark: false,
                            padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
                            child: form,
                          ),
                        ),
                      ),

                      Transform.translate(
                        offset: const Offset(0, -4),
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

// =============================================================
// MOBILE HERO
// =============================================================

class _MobileRegisterHero extends StatelessWidget {
  final VoidCallback? onBack;

  const _MobileRegisterHero({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 300,
      child: Stack(
        children: [
          // Back
          Positioned(
            top: 48,
            left: 17,
            child: _PremiumBackButton(
              onPressed: onBack,
              isDark: false,
              overBlue: true,
            ),
          ),

          Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 62, 24, 25),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const _BrandLogo(size: 82),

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
                    'Stay informed. Travel safer.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),

                  const SizedBox(height: 16),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.09),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: Colors.white.withOpacity(0.18)),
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
          ),
        ],
      ),
    );
  }
}

// =============================================================
// REGISTER CARD
// =============================================================

class _RegisterCard extends StatelessWidget {
  final bool isDark;
  final EdgeInsets padding;
  final Widget child;

  const _RegisterCard({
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

// =============================================================
// BACK BUTTON
// =============================================================

class _PremiumBackButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool isDark;
  final bool overBlue;

  const _PremiumBackButton({
    required this.onPressed,
    required this.isDark,
    this.overBlue = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color background = overBlue
        ? Colors.white.withOpacity(0.10)
        : isDark
        ? Colors.white.withOpacity(0.07)
        : Colors.white;

    final Color border = overBlue
        ? Colors.white.withOpacity(0.16)
        : isDark
        ? Colors.white12
        : const Color(0xFFE5EAF1);

    final Color iconColor = overBlue
        ? Colors.white
        : isDark
        ? Colors.white
        : const Color(0xFF172033);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border),
            boxShadow: overBlue
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
          ),
          child: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 18,
            color: iconColor,
          ),
        ),
      ),
    );
  }
}

// =============================================================
// INLINE TABLET BRAND
// =============================================================

class _InlineRegisterBrand extends StatelessWidget {
  const _InlineRegisterBrand();

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Row(
      children: [
        const _BrandLogo(size: 62),

        const SizedBox(width: 14),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'by AGOOWATCH',
                style: TextStyle(
                  color: isDark ? Colors.white : const Color(0xFF0B1F4D),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),

              const SizedBox(height: 4),

              Text(
                'Weather • Flood • Safe Routing',
                style: TextStyle(
                  color: isDark ? Colors.white54 : const Color(0xFF697386),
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

// =============================================================
// BRAND LOGO
// =============================================================

class _BrandLogo extends StatelessWidget {
  final double size;

  const _BrandLogo({this.size = 66});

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
        errorBuilder: (context, error, stackTrace) {
          return Icon(
            Icons.route_rounded,
            size: size * 0.55,
            color: const Color(0xFF0B1F4D),
          );
        },
      ),
    );
  }
}

// =============================================================
// TEXT FIELD
// =============================================================

class _RegisterTextField extends StatelessWidget {
  final TextEditingController controller;

  final String label;
  final String hint;

  final IconData icon;

  final Color fillColor;
  final Color borderColor;

  final bool obscureText;

  final TextInputAction? textInputAction;

  final TextInputType? keyboardType;

  final Iterable<String>? autofillHints;

  final TextCapitalization textCapitalization;

  final Widget? suffix;

  final String? Function(String?)? validator;

  final ValueChanged<String>? onChanged;

  final ValueChanged<String>? onFieldSubmitted;

  const _RegisterTextField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    required this.fillColor,
    required this.borderColor,
    this.obscureText = false,
    this.textInputAction,
    this.keyboardType,
    this.autofillHints,
    this.textCapitalization = TextCapitalization.none,
    this.suffix,
    this.validator,
    this.onChanged,
    this.onFieldSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      autofillHints: autofillHints,
      textCapitalization: textCapitalization,
      validator: validator,
      onChanged: onChanged,
      onFieldSubmitted: onFieldSubmitted,
      style: TextStyle(
        color: isDark ? Colors.white : const Color(0xFF172033),
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,

        hintStyle: TextStyle(
          color: isDark ? Colors.white30 : const Color(0xFFA3ACBA),
          fontWeight: FontWeight.w400,
        ),

        labelStyle: TextStyle(
          color: isDark ? Colors.white60 : const Color(0xFF697386),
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

// =============================================================
// PASSWORD STRENGTH
// =============================================================

class _PasswordStrength extends StatelessWidget {
  final double strength;
  final String label;
  final Color color;
  final bool isDark;

  const _PasswordStrength({
    required this.strength,
    required this.label,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Text(
              'Password strength',
              style: TextStyle(
                color: isDark ? Colors.white54 : const Color(0xFF7A8495),
                fontSize: 11.5,
              ),
            ),

            const Spacer(),

            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),

        const SizedBox(height: 7),

        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            value: strength,
            minHeight: 5,
            backgroundColor: isDark ? Colors.white12 : const Color(0xFFE9EDF3),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

// =============================================================
// TERMS CARD
// =============================================================

class _TermsCard extends StatelessWidget {
  final bool value;
  final bool isDark;
  final ValueChanged<bool?>? onChanged;

  const _TermsCard({
    required this.value,
    required this.isDark,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    const Color blue = Color(0xFF1687FF);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: value
            ? blue.withOpacity(isDark ? 0.10 : 0.05)
            : isDark
            ? Colors.white.withOpacity(0.025)
            : const Color(0xFFFAFBFD),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: value
              ? blue.withOpacity(0.45)
              : isDark
              ? Colors.white12
              : const Color(0xFFE3E8F0),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 30,
            height: 30,
            child: Checkbox(
              value: value,
              onChanged: onChanged,
              activeColor: blue,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(5),
              ),
            ),
          ),

          const SizedBox(width: 7),

          Expanded(
            child: RichText(
              text: TextSpan(
                style: TextStyle(
                  color: isDark ? Colors.white70 : const Color(0xFF4B5565),
                  fontSize: 12.5,
                ),
                children: const [
                  TextSpan(text: 'I agree to the '),
                  TextSpan(
                    text: 'Terms & Conditions',
                    style: TextStyle(
                      color: blue,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================
// VERIFICATION NOTICE
// =============================================================

class _VerificationNotice extends StatelessWidget {
  final bool isDark;

  const _VerificationNotice({required this.isDark});

  @override
  Widget build(BuildContext context) {
    const Color blue = Color(0xFF1687FF);

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isDark ? blue.withOpacity(0.08) : const Color(0xFFF1F8FF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: blue.withOpacity(0.22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: blue.withOpacity(0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.mark_email_read_outlined,
              size: 17,
              color: blue,
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Email verification',
                  style: TextStyle(
                    color: isDark ? Colors.white : const Color(0xFF22314D),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  'A verification link will be sent to your email before you can access your account.',
                  style: TextStyle(
                    color: isDark ? Colors.white54 : const Color(0xFF687386),
                    fontSize: 10.8,
                    height: 1.4,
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

// =============================================================
// HERO FEATURE CHIP
// =============================================================

class _HeroFeatureChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _HeroFeatureChip({required this.icon, required this.label});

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

// =============================================================
// HERO STATUS CARD
// =============================================================

class _HeroStatusCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _HeroStatusCard({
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

// =============================================================
// ROUTE POINT
// =============================================================

class _RoutePoint extends StatelessWidget {
  final Color color;

  const _RoutePoint({required this.color});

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

// =============================================================
// PULSING STATUS
// =============================================================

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

// =============================================================
// DESKTOP GRID PAINTER
// =============================================================

class _RegisterGridPainter extends CustomPainter {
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

// =============================================================
// DESKTOP ROUTE PAINTER
// =============================================================

class _RegisterRoutePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Map grid
    final Paint grid = Paint()
      ..color = Colors.white.withOpacity(0.045)
      ..strokeWidth = 1;

    for (double x = 20; x < size.width; x += 55) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }

    for (double y = 18; y < size.height; y += 35) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    // Secondary road
    final Paint road = Paint()
      ..color = Colors.white.withOpacity(0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    final Path secondary = Path()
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

    canvas.drawPath(secondary, road);

    // Main route
    final Path route = Path()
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

    // Glow
    final Paint glow = Paint()
      ..color = const Color(0xFF61C5FF).withOpacity(0.18)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 11;

    canvas.drawPath(route, glow);

    // Route
    final Paint active = Paint()
      ..color = const Color(0xFF61C5FF)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4;

    canvas.drawPath(route, active);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return false;
  }
}

// =============================================================
// MOBILE / TABLET BACKGROUND PAINTER
// =============================================================

class _RegisterBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // ==========================================================
    // GRID
    // ==========================================================

    final Paint grid = Paint()
      ..color = Colors.white.withOpacity(0.018)
      ..strokeWidth = 1;

    const double spacing = 58;

    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }

    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    // ==========================================================
    // SUBTLE ROUTE
    // ==========================================================

    final Path route = Path();

    route.moveTo(-20, size.height * 0.60);

    route.cubicTo(
      size.width * 0.20,
      size.height * 0.50,
      size.width * 0.30,
      size.height * 0.74,
      size.width * 0.52,
      size.height * 0.66,
    );

    route.cubicTo(
      size.width * 0.75,
      size.height * 0.58,
      size.width * 0.78,
      size.height * 0.80,
      size.width + 30,
      size.height * 0.72,
    );

    final Paint glow = Paint()
      ..color = const Color(0xFF58BFFF).withOpacity(0.04)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(route, glow);

    final Paint road = Paint()
      ..color = Colors.white.withOpacity(0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(route, road);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return false;
  }
}
