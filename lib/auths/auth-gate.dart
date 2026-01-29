// lib/authgate.dart — decides between LoginPage and HomePage based on FirebaseAuth
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../screens/home-screen.dart';
import 'loginpage.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // Loading state
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // Error state (rare but handle it)
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 40, color: Colors.red),
                  const SizedBox(height: 12),
                  Text('Auth stream error: ${snapshot.error}'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => FirebaseAuth.instance.signOut(),
                    child: const Text('Retry'),
                  )
                ],
              ),
            ),
          );
        }

        final user = snapshot.data;
        if (user != null) {
          // Optional: require email verification
          // if (!user.emailVerified) return const VerifyEmailPage();
          return const HomePage();
        }
        return const LoginPage();
      },
    );
  }
}

