import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

class GoogleSignInService {
  static Future<void>? _initialization;

  static Future<UserCredential> signIn() async {
    final auth = FirebaseAuth.instance;
    final UserCredential credential;
    if (kIsWeb) {
      credential = await auth.signInWithPopup(
        GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'}),
      );
    } else if (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      try {
        await (_initialization ??= GoogleSignIn.instance.initialize());
      } catch (_) {
        _initialization = null;
        rethrow;
      }
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw FirebaseAuthException(code: 'missing-google-id-token');
      }
      credential = await auth.signInWithCredential(
        GoogleAuthProvider.credential(idToken: idToken),
      );
    } else {
      throw FirebaseAuthException(code: 'google-platform-unsupported');
    }

    final user = credential.user;
    if (user != null) {
      final db = FirebaseFirestore.instance;
      final profile = db.collection('users').doc(user.uid);
      // Returning users retain their role, profile, and vehicle preferences.
      await db.runTransaction((transaction) async {
        final snapshot = await transaction.get(profile);
        if (!snapshot.exists) {
          transaction.set(profile, {
            'uid': user.uid,
            'email': user.email,
            'fullName': user.displayName ?? '',
            'displayName': user.displayName ?? '',
            'photoURL': user.photoURL,
            'provider': 'google.com',
            'role': 'user',
            'status': 'active',
            'emailVerified': user.emailVerified,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      });
    }
    return credential;
  }
}
