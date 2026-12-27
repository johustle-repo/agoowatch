import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flood_nav/auths/auth-gate.dart';
import 'package:flood_nav/auths/loginpage.dart';
import 'package:flood_nav/auths/verify-email.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Auth extends Fake implements FirebaseAuth {
  User? user;
  bool failSignOut = false;
  int signOutCalls = 0;
  final changes = StreamController<User?>.broadcast();

  @override
  User? get currentUser => user;

  @override
  Stream<User?> userChanges() async* {
    yield user;
    yield* changes.stream;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    if (failSignOut)
      throw FirebaseAuthException(code: 'network-request-failed');
    user = null;
    changes.add(null);
  }
}

class _User extends Fake implements User {
  int reloadCalls = 0;
  @override
  String get email => 'test@example.com';
  @override
  bool get emailVerified => false;
  @override
  Future<void> reload() async {
    reloadCalls++;
  }
}

void main() {
  for (final throughGate in [false, true]) {
    testWidgets(
      'switch account from ${throughGate ? 'AuthGate' : 'standalone root'}',
      (tester) async {
        final auth = _Auth()..user = _User();
        await tester.pumpWidget(
          MaterialApp(
            home: throughGate
                ? AuthGate(auth: auth)
                : VerifyEmailPage(auth: auth),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        final button = find.widgetWithText(TextButton, 'Use another account');
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        expect(auth.signOutCalls, 1);
        expect(find.byType(LoginPage), findsOneWidget);
        expect(find.byType(VerifyEmailPage), findsNothing);
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        expect(navigator.canPop(), isFalse);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await auth.changes.close();
      },
    );
  }

  testWidgets('failed sign-out permits retry and keeps verification polling', (
    tester,
  ) async {
    final user = _User();
    final auth = _Auth()
      ..user = user
      ..failSignOut = true;
    await tester.pumpWidget(MaterialApp(home: VerifyEmailPage(auth: auth)));
    await tester.pump();
    final button = find.widgetWithText(TextButton, 'Use another account');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    expect(find.text('Unable to sign out.'), findsOneWidget);
    final reloads = user.reloadCalls;
    await tester.pump(const Duration(seconds: 4));
    expect(user.reloadCalls, greaterThan(reloads));
    auth.failSignOut = false;
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.byType(LoginPage), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await auth.changes.close();
  });
}
