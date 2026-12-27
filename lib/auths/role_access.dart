import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// Claims grant privileges; the server-owned access record can revoke them.
bool hasAdminAccess(
  Map<String, dynamic>? claims,
  Map<String, dynamic>? access,
) =>
    claims?['admin'] == true &&
    access?['role'] == 'admin' &&
    access?['status'] == 'active';

class RoleAccess extends StatefulWidget {
  const RoleAccess({
    super.key,
    required this.member,
    required this.admin,
    this.loadClaims,
    this.accessChanges,
  });
  final Widget member, admin;
  final Future<Map<String, dynamic>> Function()? loadClaims;
  final Stream<Map<String, dynamic>>? accessChanges;
  @override
  State<RoleAccess> createState() => _RoleAccessState();
}

class _RoleAccessState extends State<RoleAccess> {
  late Future<Map<String, dynamic>> _token;
  late Stream<Map<String, dynamic>> _access;
  @override
  void initState() {
    super.initState();
    _token =
        widget.loadClaims?.call() ??
        FirebaseAuth.instance.currentUser!
            .getIdTokenResult(true)
            .then((token) => token.claims ?? <String, dynamic>{});
    _access =
        widget.accessChanges ??
        FirebaseFirestore.instance
            .doc('access/${FirebaseAuth.instance.currentUser!.uid}')
            .snapshots()
            .map((snapshot) => snapshot.data() ?? <String, dynamic>{});
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _token,
    builder: (context, token) => StreamBuilder<Map<String, dynamic>>(
      stream: _access,
      builder: (context, access) {
        if (token.hasError || access.hasError) {
          return AccessMessage(
            message:
                'Unable to check account access. Check your connection and sign in again.',
          );
        }
        if (!token.hasData || !access.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (access.data?['status'] == 'suspended') {
          return const AccessMessage(
            message: 'Your account is suspended. Contact the administrator.',
          );
        }
        return hasAdminAccess(token.data, access.data)
            ? widget.admin
            : widget.member;
      },
    ),
  );
}

class AccessMessage extends StatelessWidget {
  const AccessMessage({super.key, required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.admin_panel_settings_outlined, size: 48),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () async {
                await FirebaseAuth.instance.signOut();
                if (context.mounted) {
                  Navigator.of(context).popUntil((route) => route.isFirst);
                }
              },
              child: const Text('Sign out'),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Sits above the Navigator so suspension also covers already-open routes.
class SessionAccessGuard extends StatelessWidget {
  const SessionAccessGuard({super.key, required this.child, this.auth});
  final Widget child;
  final FirebaseAuth? auth;
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: (auth ?? FirebaseAuth.instance).authStateChanges(),
    builder: (context, auth) {
      final user = auth.data;
      if (user == null || !user.emailVerified) return child;
      return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .doc('access/${user.uid}')
            .snapshots(),
        builder: (context, access) {
          if (access.data?.data()?['status'] == 'suspended') {
            return Directionality(
              textDirection: TextDirection.ltr,
              child: Material(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Account suspended. Contact the administrator.',
                      ),
                      TextButton(
                        onPressed: () => FirebaseAuth.instance.signOut(),
                        child: const Text('Sign out'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
          return child;
        },
      );
    },
  );
}
