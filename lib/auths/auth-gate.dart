// lib/auths/authgate.dart
//
// Central authentication routing:
// 1. Not logged in -> LoginPage
// 2. Logged in but email not verified -> VerifyEmailPage
// 3. Logged in and verified -> HomePage

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../screens/home-screen.dart';
import 'loginpage.dart';
import 'verify-email.dart';
import 'role_access.dart';
import '../screens/admin/admin_page.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key, this.auth});

  final FirebaseAuth? auth;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      // userChanges() also reacts to user.reload()
      stream: (auth ?? FirebaseAuth.instance).userChanges(),

      builder: (context, snapshot) {
        // =====================================================
        // LOADING
        // =====================================================

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // =====================================================
        // ERROR
        // =====================================================

        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 48,
                      color: Colors.red,
                    ),

                    const SizedBox(height: 16),

                    const Text(
                      'Authentication Error',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text('${snapshot.error}', textAlign: TextAlign.center),

                    const SizedBox(height: 20),

                    FilledButton(
                      onPressed: () async {
                        await (auth ?? FirebaseAuth.instance).signOut();
                      },
                      child: const Text('Return to Sign In'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final User? user = snapshot.data;

        // =====================================================
        // NOT SIGNED IN
        // =====================================================

        if (user == null) {
          return const LoginPage();
        }

        // =====================================================
        // SIGNED IN BUT EMAIL NOT VERIFIED
        // =====================================================

        if (!user.emailVerified) {
          return VerifyEmailPage(auth: auth);
        }

        // =====================================================
        // VERIFIED USER
        // =====================================================

        return RoleAccess(
          key: ValueKey(user.uid),
          member: const HomePage(),
          admin: const AdminPage(),
        );
      },
    );
  }
}
