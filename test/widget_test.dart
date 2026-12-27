// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flood_nav/main.dart';
import 'package:firebase_auth/firebase_auth.dart';

class _SignedOutAuth extends Fake implements FirebaseAuth {
  @override
  Stream<User?> authStateChanges() => const Stream.empty();
}

void main() {
  testWidgets('FloodNav launches with its branded loading experience', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(FloodNavApp(auth: _SignedOutAuth()));

    expect(find.byType(FloodNavApp), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.textContaining('Flood Monitoring'), findsOneWidget);

    // Remove the splash before its navigation callback, then let the timer end.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1201));
  });
}
