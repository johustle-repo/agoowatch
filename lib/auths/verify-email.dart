// lib/auths/verify-email.dart
//
// AGOOWATCH Premium Responsive Email Verification Page
//
// Desktop/Web:
//   - Verification card on LEFT
//   - Premium safety/activation panel on RIGHT
//
// Tablet:
//   - Centered verification card
//
// Mobile:
//   - Full-screen AGOOWATCH blue background
//   - Floating white verification card
//
// IMPORTANT:
// This page does NOT automatically send another verification email
// when loaded because registration already sends one.
//
// No additional packages required.

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'auth-gate.dart';

// ============================================================
// COLORS
// ============================================================

const Color kNavy = Color(0xFF0B1F4D);
const Color kBlue = Color(0xFF1687FF);
const Color kCyan = Color(0xFF37B9F6);

const Color kBackground = Color(0xFFF4F7FB);
const Color kText = Color(0xFF172033);
const Color kMuted = Color(0xFF697386);

// ============================================================
// VERIFY EMAIL PAGE
// ============================================================

class VerifyEmailPage extends StatefulWidget {
  const VerifyEmailPage({super.key, this.auth});

  final FirebaseAuth? auth;

  @override
  State<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends State<VerifyEmailPage>
    with WidgetsBindingObserver {
  late final FirebaseAuth _auth;
  bool _switchingAccount = false;

  bool _busy = false;
  bool _checkingSilently = false;

  bool _canResend = true;
  int _cooldown = 0;

  Timer? _cooldownTimer;
  Timer? _verificationTimer;

  // ==========================================================
  // INIT
  // ==========================================================

  @override
  void initState() {
    super.initState();
    _auth = widget.auth ?? FirebaseAuth.instance;

    WidgetsBinding.instance.addObserver(this);

    // Check once when the page opens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkVerified(silent: true);
    });

    // Automatically check every few seconds.
    //
    // This is helpful when the user verifies the email in
    // another tab/browser window and returns to the app.
    _verificationTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      _checkVerified(silent: true);
    });
  }

  // ==========================================================
  // APP / BROWSER RESUME
  // ==========================================================

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkVerified(silent: true);
    }
  }

  // ==========================================================
  // DISPOSE
  // ==========================================================

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    _cooldownTimer?.cancel();
    _verificationTimer?.cancel();

    super.dispose();
  }

  // ==========================================================
  // CHECK VERIFICATION
  // ==========================================================

  Future<void> _checkVerified({bool silent = false}) async {
    if (!mounted || _checkingSilently || _busy || _switchingAccount) {
      return;
    }

    final User? user = _auth.currentUser;

    if (user == null) {
      return;
    }

    if (silent) {
      _checkingSilently = true;
    } else {
      if (mounted) {
        setState(() {
          _busy = true;
        });
      }
    }

    try {
      // Reload user data from Firebase.
      await user.reload();

      if (!mounted || _switchingAccount) return;

      final User? refreshedUser = _auth.currentUser;

      if (refreshedUser == null) {
        return;
      }

      // ======================================================
      // VERIFIED
      // ======================================================

      if (refreshedUser.emailVerified) {
        _verificationTimer?.cancel();

        if (!mounted) return;

        if (!silent) {
          _showSnack('Email verified successfully. Welcome!');
        }

        // Restore the authentication entry point even for legacy root routes.
        _returnToAuthGate();

        return;
      }

      // ======================================================
      // NOT VERIFIED
      // ======================================================

      if (!silent && mounted) {
        _showSnack(
          'Your email is not verified yet. Check your inbox or spam folder.',
          isError: true,
        );
      }
    } on FirebaseAuthException catch (e) {
      if (!silent) {
        _showSnack(_mapFirebaseError(e.code), isError: true);
      }
    } catch (e) {
      if (!silent) {
        _showSnack(
          'Unable to check verification status. Please try again.',
          isError: true,
        );
      }

      debugPrint('Verification check error: $e');
    } finally {
      _checkingSilently = false;

      if (!silent && mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // ==========================================================
  // RESEND VERIFICATION EMAIL
  // ==========================================================

  Future<void> _sendVerificationEmail() async {
    if (!_canResend || _busy) {
      return;
    }

    final User? user = _auth.currentUser;

    if (user == null) {
      _showSnack('No authenticated user was found.', isError: true);

      return;
    }

    setState(() {
      _busy = true;
    });

    try {
      // Check first in case the user is already verified.
      await user.reload();

      final User? refreshedUser = _auth.currentUser;

      if (refreshedUser == null) {
        throw Exception('User session not found.');
      }

      if (refreshedUser.emailVerified) {
        if (!mounted) return;

        _returnToAuthGate();

        return;
      }

      await refreshedUser.sendEmailVerification();

      if (!mounted) return;

      _showSnack('Verification email sent to ${refreshedUser.email}.');

      _startCooldown();
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      _showSnack(_mapFirebaseError(e.code), isError: true);
    } catch (e) {
      if (!mounted) return;

      _showSnack(
        'Unable to resend verification email. Please try again.',
        isError: true,
      );

      debugPrint('Resend verification error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // ==========================================================
  // RESEND COOLDOWN
  // ==========================================================

  void _startCooldown() {
    _cooldownTimer?.cancel();

    setState(() {
      _canResend = false;
      _cooldown = 60;
    });

    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_cooldown <= 1) {
        timer.cancel();

        setState(() {
          _cooldown = 0;
          _canResend = true;
        });

        return;
      }

      setState(() {
        _cooldown--;
      });
    });
  }

  // ==========================================================
  // COPY EMAIL
  // ==========================================================

  Future<void> _copyEmail() async {
    final String? email = _auth.currentUser?.email;

    if (email == null || email.isEmpty) {
      return;
    }

    await Clipboard.setData(ClipboardData(text: email));

    if (!mounted) return;

    _showSnack('Email address copied.');
  }

  // ==========================================================
  // SIGN OUT
  // ==========================================================

  Future<void> _signOut() async {
    if (_busy) return;

    setState(() {
      _busy = true;
      _switchingAccount = true;
    });

    try {
      await _auth.signOut();

      _verificationTimer?.cancel();

      if (!mounted) return;

      // Also works when an older registration flow made this the root route.
      _returnToAuthGate();
    } catch (e) {
      if (!mounted) return;

      _switchingAccount = false;
      _showSnack('Unable to sign out.', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  void _returnToAuthGate() {
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => AuthGate(auth: _auth)),
      (route) => false,
    );
  }

  // ==========================================================
  // SNACKBAR
  // ==========================================================

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;

    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    messenger.hideCurrentSnackBar();

    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? const Color(0xFFC62828) : kNavy,
        margin: const EdgeInsets.all(18),
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Row(
          children: [
            Icon(
              isError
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

  // ==========================================================
  // FIREBASE ERROR
  // ==========================================================

  String _mapFirebaseError(String code) {
    switch (code) {
      case 'too-many-requests':
        return 'Too many requests. Please wait before trying again.';

      case 'network-request-failed':
        return 'Network error. Check your internet connection.';

      case 'user-token-expired':
        return 'Your session has expired. Please sign in again.';

      default:
        return 'Authentication error ($code).';
    }
  }

  // ==========================================================
  // BUILD
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    final User? user = _auth.currentUser;

    final String email = user?.email ?? 'your email address';

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: isDark ? const Color(0xFF0F1420) : kBackground,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final double width = constraints.maxWidth;

          // ==================================================
          // DESKTOP / WEB
          // ==================================================

          if (width >= 1000) {
            return _DesktopVerifyLayout(
              isDark: isDark,
              content: _buildVerificationContent(
                context,
                email: email,
                isDark: isDark,
                compact: false,
              ),
            );
          }

          // ==================================================
          // TABLET
          // ==================================================

          if (width >= 600) {
            return _TabletVerifyLayout(
              isDark: isDark,
              bottomInset: bottomInset,
              content: _buildVerificationContent(
                context,
                email: email,
                isDark: isDark,
                compact: false,
              ),
            );
          }

          // ==================================================
          // MOBILE
          // ==================================================

          return _MobileVerifyLayout(
            bottomInset: bottomInset,
            content: _buildVerificationContent(
              context,
              email: email,
              isDark: false,
              compact: true,
            ),
          );
        },
      ),
    );
  }

  // ==========================================================
  // VERIFICATION CARD CONTENT
  // ==========================================================

  Widget _buildVerificationContent(
    BuildContext context, {
    required String email,
    required bool isDark,
    required bool compact,
  }) {
    final Color headingColor = isDark ? Colors.white : kText;

    final Color secondaryColor = isDark ? Colors.white60 : kMuted;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ====================================================
        // ICON
        // ====================================================
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFE9F3FF), Color(0xFFDCEBFF)],
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.mark_email_read_outlined,
              color: kNavy,
              size: 30,
            ),
          ),
        ),

        SizedBox(height: compact ? 20 : 24),

        // ====================================================
        // TITLE
        // ====================================================
        Text(
          'Verify your email',
          style: TextStyle(
            color: headingColor,
            fontSize: compact ? 27 : 31,
            height: 1.1,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
        ),

        const SizedBox(height: 9),

        Text(
          'We sent a secure verification link to your email address.',
          style: TextStyle(
            color: secondaryColor,
            fontSize: compact ? 13.3 : 14,
            height: 1.5,
          ),
        ),

        SizedBox(height: compact ? 20 : 24),

        // ====================================================
        // EMAIL CARD
        // ====================================================
        Container(
          padding: const EdgeInsets.fromLTRB(15, 13, 8, 13),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withOpacity(0.04)
                : const Color(0xFFF7F9FC),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: isDark ? Colors.white12 : const Color(0xFFE3E8F0),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: kBlue.withOpacity(0.09),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.alternate_email_rounded,
                  color: kBlue,
                  size: 18,
                ),
              ),

              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Verification sent to',
                      style: TextStyle(color: secondaryColor, fontSize: 10.5),
                    ),

                    const SizedBox(height: 2),

                    Text(
                      email,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: headingColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),

              IconButton(
                tooltip: 'Copy email',
                onPressed: _copyEmail,
                icon: const Icon(
                  Icons.content_copy_rounded,
                  size: 18,
                  color: kBlue,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // ====================================================
        // STEPS
        // ====================================================
        const _VerificationSteps(),

        const SizedBox(height: 20),

        // ====================================================
        // INSTRUCTION
        // ====================================================
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: kBlue.withOpacity(isDark ? 0.07 : 0.045),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: kBlue.withOpacity(0.16)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline_rounded, size: 18, color: kBlue),

              const SizedBox(width: 10),

              Expanded(
                child: Text(
                  'Open your inbox, tap the verification link, then return here. We will automatically detect once your email is verified.',
                  style: TextStyle(
                    color: secondaryColor,
                    fontSize: 11.8,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),

        SizedBox(height: compact ? 20 : 24),

        // ====================================================
        // PRIMARY BUTTON
        // ====================================================
        SizedBox(
          height: 56,
          child: FilledButton(
            onPressed: _busy
                ? null
                : () {
                    _checkVerified();
                  },
            style: FilledButton.styleFrom(
              backgroundColor: kNavy,
              foregroundColor: Colors.white,
              disabledBackgroundColor: kNavy.withOpacity(0.55),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
            child: _busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.verified_outlined, size: 19),

                      SizedBox(width: 8),

                      Text(
                        "I've verified my email",
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
          ),
        ),

        const SizedBox(height: 12),

        // ====================================================
        // RESEND
        // ====================================================
        SizedBox(
          height: 50,
          child: OutlinedButton(
            onPressed: (!_canResend || _busy) ? null : _sendVerificationEmail,
            style: OutlinedButton.styleFrom(
              foregroundColor: kNavy,
              side: BorderSide(
                color: isDark ? Colors.white12 : const Color(0xFFDDE3EC),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.send_outlined, size: 17),

                const SizedBox(width: 8),

                Text(
                  _canResend
                      ? 'Resend verification email'
                      : 'Resend available in ${_cooldown}s',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // ====================================================
        // AUTOMATIC CHECK INDICATOR
        // ====================================================
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                color: Color(0xFF65D879),
                shape: BoxShape.circle,
              ),
            ),

            const SizedBox(width: 7),

            Flexible(
              child: Text(
                'Automatically checking verification status',
                textAlign: TextAlign.center,
                style: TextStyle(color: secondaryColor, fontSize: 10.5),
              ),
            ),
          ],
        ),

        const SizedBox(height: 11),

        // ====================================================
        // SIGN OUT
        // ====================================================
        Center(
          child: TextButton.icon(
            onPressed: _busy ? null : _signOut,
            icon: Icon(
              Icons.logout_rounded,
              size: 16,
              color: isDark ? Colors.white54 : kMuted,
            ),
            label: Text(
              'Use another account',
              style: TextStyle(
                color: isDark ? Colors.white54 : kMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================
// DESKTOP LAYOUT
// VERIFICATION CARD LEFT / HERO RIGHT
// ============================================================

class _DesktopVerifyLayout extends StatelessWidget {
  final bool isDark;
  final Widget content;

  const _DesktopVerifyLayout({required this.isDark, required this.content});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // ======================================================
        // LEFT SIDE
        // ======================================================
        Expanded(
          flex: 9,
          child: Container(
            color: isDark ? const Color(0xFF0F1420) : const Color(0xFFF6F8FC),
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 48,
                    vertical: 40,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 500),
                    child: _VerifyCard(
                      isDark: isDark,
                      padding: const EdgeInsets.fromLTRB(34, 34, 34, 28),
                      child: content,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),

        // ======================================================
        // RIGHT SIDE
        // ======================================================
        const Expanded(flex: 11, child: _VerifyDesktopHero()),
      ],
    );
  }
}

// ============================================================
// DESKTOP HERO
// ============================================================

class _VerifyDesktopHero extends StatelessWidget {
  const _VerifyDesktopHero();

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
                  child: CustomPaint(painter: _VerifyGridPainter()),
                ),

                // Glow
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

                Positioned(
                  left: -180,
                  bottom: -180,
                  child: Container(
                    width: 450,
                    height: 450,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF38A8FF).withOpacity(0.12),
                    ),
                  ),
                ),

                Positioned(
                  right: 45,
                  top: constraints.maxHeight * 0.38,
                  child: Icon(
                    Icons.mark_email_read_outlined,
                    size: 230,
                    color: Colors.white.withOpacity(0.021),
                  ),
                ),

                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(54, 38, 54, 42),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // =======================================
                        // BRAND
                        // =======================================
                        Row(
                          children: [
                            const _VerifyLogo(),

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

                        SizedBox(height: shortHeight ? 36 : 56),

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
                                Icons.verified_user_outlined,
                                color: Color(0xFF81E77B),
                                size: 16,
                              ),

                              SizedBox(width: 8),

                              Text(
                                'SECURE ACCOUNT ACTIVATION',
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
                          'One last step.\nStay connected.',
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
                            'Verify your email to activate your account and receive weather information, flood alerts, and safer route guidance.',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 15,
                              height: 1.6,
                            ),
                          ),
                        ),

                        const SizedBox(height: 25),

                        // =======================================
                        // CHIPS
                        // =======================================
                        const Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _HeroChip(
                              icon: Icons.lock_outline_rounded,
                              label: 'Secure Account',
                            ),
                            _HeroChip(
                              icon: Icons.notifications_active_outlined,
                              label: 'Safety Alerts',
                            ),
                            _HeroChip(
                              icon: Icons.alt_route_rounded,
                              label: 'Safe Routing',
                            ),
                          ],
                        ),

                        SizedBox(height: shortHeight ? 20 : 30),

                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 640),
                              child: const _ActivationProgressCard(),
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
// ACTIVATION CARD
// ============================================================

class _ActivationProgressCard extends StatelessWidget {
  const _ActivationProgressCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.075),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.13)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Row(
            children: [
              Icon(Icons.security_rounded, color: Color(0xFF80E479), size: 22),

              SizedBox(width: 11),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Account activation',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    SizedBox(height: 3),

                    Text(
                      'You are almost ready',
                      style: TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                  ],
                ),
              ),

              Text(
                '2 OF 3',
                style: TextStyle(
                  color: Color(0xFF8BF29C),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),

          const SizedBox(height: 19),

          // Progress
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: 0.66,
              minHeight: 6,
              backgroundColor: Colors.white.withOpacity(0.08),
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xFF79DF84),
              ),
            ),
          ),

          const SizedBox(height: 18),

          const Row(
            children: [
              Expanded(
                child: _ActivationStep(
                  icon: Icons.person_add_alt_1_rounded,
                  title: 'Account',
                  subtitle: 'Created',
                  complete: true,
                ),
              ),

              SizedBox(width: 8),

              Expanded(
                child: _ActivationStep(
                  icon: Icons.mark_email_read_outlined,
                  title: 'Email',
                  subtitle: 'Verify now',
                  active: true,
                ),
              ),

              SizedBox(width: 8),

              Expanded(
                child: _ActivationStep(
                  icon: Icons.home_outlined,
                  title: 'Access',
                  subtitle: 'Next',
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
// ACTIVATION STEP
// ============================================================

class _ActivationStep extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  final bool complete;
  final bool active;

  const _ActivationStep({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.complete = false,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color iconColor = complete
        ? const Color(0xFF7BE487)
        : active
        ? const Color(0xFF83D3FF)
        : Colors.white38;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(active ? 0.08 : 0.045),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.white.withOpacity(active ? 0.13 : 0.07),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 18),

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
                  subtitle,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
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
// TABLET
// ============================================================

class _TabletVerifyLayout extends StatelessWidget {
  final bool isDark;
  final double bottomInset;
  final Widget content;

  const _TabletVerifyLayout({
    required this.isDark,
    required this.bottomInset,
    required this.content,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: Container(
            color: isDark ? const Color(0xFF0F1420) : kBackground,
          ),
        ),

        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 270,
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

        SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(30, 90, 30, bottomInset + 40),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 530),
                child: _VerifyCard(
                  isDark: isDark,
                  padding: const EdgeInsets.fromLTRB(36, 34, 36, 30),
                  child: content,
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
// MOBILE
// ============================================================

class _MobileVerifyLayout extends StatelessWidget {
  final double bottomInset;
  final Widget content;

  const _MobileVerifyLayout({required this.bottomInset, required this.content});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          children: [
            // Background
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

            Positioned.fill(child: CustomPaint(painter: _VerifyGridPainter())),

            // Glow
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

            Positioned(
              right: -190,
              bottom: -110,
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
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.only(bottom: bottomInset + 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    children: [
                      const _MobileVerifyHero(),

                      Transform.translate(
                        offset: const Offset(0, -24),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          child: _VerifyCard(
                            isDark: false,
                            padding: const EdgeInsets.fromLTRB(22, 27, 22, 23),
                            child: content,
                          ),
                        ),
                      ),

                      Transform.translate(
                        offset: const Offset(0, -5),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 28),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _StaticOnlineDot(),

                                  SizedBox(width: 7),

                                  Text(
                                    'AGOOWATCH SAFETY NETWORK',
                                    style: TextStyle(
                                      color: Colors.white60,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.1,
                                    ),
                                  ),
                                ],
                              ),

                              SizedBox(height: 10),

                              Text(
                                'Weather • Flood Monitoring • Safe Routing',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white54,
                                  fontSize: 10.5,
                                ),
                              ),

                              SizedBox(height: 30),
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

class _MobileVerifyHero extends StatelessWidget {
  const _MobileVerifyHero();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 285,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 48, 24, 25),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const _VerifyLogo(size: 82),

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
                'Secure your account. Stay connected.',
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
    );
  }
}

// ============================================================
// VERIFY CARD
// ============================================================

class _VerifyCard extends StatelessWidget {
  final bool isDark;
  final EdgeInsets padding;
  final Widget child;

  const _VerifyCard({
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
// VERIFICATION STEPS
// ============================================================

class _VerificationSteps extends StatelessWidget {
  const _VerificationSteps();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const _MiniStep(number: '1', text: 'Open inbox', complete: true),

        Expanded(child: Container(height: 1, color: const Color(0xFFDDE4EC))),

        const _MiniStep(number: '2', text: 'Verify email', active: true),

        Expanded(child: Container(height: 1, color: const Color(0xFFDDE4EC))),

        const _MiniStep(number: '3', text: 'Continue'),
      ],
    );
  }
}

// ============================================================
// MINI STEP
// ============================================================

class _MiniStep extends StatelessWidget {
  final String number;
  final String text;

  final bool complete;
  final bool active;

  const _MiniStep({
    required this.number,
    required this.text,
    this.complete = false,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color circleColor = complete
        ? const Color(0xFF65D879)
        : active
        ? kBlue
        : const Color(0xFFE3E8EF);

    final Color textColor = active || complete ? kText : kMuted;

    return SizedBox(
      width: 72,
      child: Column(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: circleColor,
              shape: BoxShape.circle,
            ),
            child: complete
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 16)
                : Text(
                    number,
                    style: TextStyle(
                      color: active ? Colors.white : kMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),

          const SizedBox(height: 6),

          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: textColor,
              fontSize: 9.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// LOGO
// ============================================================

class _VerifyLogo extends StatelessWidget {
  final double size;

  const _VerifyLogo({this.size = 66});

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
        // SAME AS LOGIN/REGISTER
        'images/logo.png',

        fit: BoxFit.contain,

        errorBuilder: (context, error, stackTrace) {
          return Icon(Icons.route_rounded, color: kNavy, size: size * 0.55);
        },
      ),
    );
  }
}

// ============================================================
// HERO CHIP
// ============================================================

class _HeroChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _HeroChip({required this.icon, required this.label});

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
          Icon(icon, color: const Color(0xFF8DD5FF), size: 17),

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
// ONLINE DOT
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

class _StaticOnlineDot extends StatelessWidget {
  const _StaticOnlineDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6,
      height: 6,
      decoration: const BoxDecoration(
        color: Color(0xFF7DEA83),
        shape: BoxShape.circle,
      ),
    );
  }
}

// ============================================================
// BACKGROUND GRID
// ============================================================

class _VerifyGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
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

    // Decorative safe-route line
    final Path route = Path();

    route.moveTo(-30, size.height * 0.65);

    route.cubicTo(
      size.width * 0.25,
      size.height * 0.54,
      size.width * 0.34,
      size.height * 0.75,
      size.width * 0.56,
      size.height * 0.65,
    );

    route.cubicTo(
      size.width * 0.78,
      size.height * 0.56,
      size.width * 0.80,
      size.height * 0.79,
      size.width + 30,
      size.height * 0.70,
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
