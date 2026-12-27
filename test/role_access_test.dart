import 'package:flutter_test/flutter_test.dart';
import 'package:flood_nav/auths/role_access.dart';
import 'dart:async';
import 'package:flutter/material.dart';

void main() {
  testWidgets(
    'role routing waits for access, selects admin, and reacts to revocation',
    (tester) async {
      final access = StreamController<Map<String, dynamic>>.broadcast();
      await tester.pumpWidget(
        MaterialApp(
          home: RoleAccess(
            loadClaims: () async => {'admin': true},
            accessChanges: access.stream,
            member: const Text('Member dashboard'),
            admin: const Text('Admin workspace'),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Admin workspace'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      access.add({'role': 'admin', 'status': 'active'});
      await tester.pump();
      expect(find.text('Admin workspace'), findsOneWidget);
      access.add({'role': 'user', 'status': 'active'});
      await tester.pump();
      expect(find.text('Member dashboard'), findsOneWidget);
      expect(find.text('Admin workspace'), findsNothing);
      access.add({'role': 'user', 'status': 'suspended'});
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('Your account is suspended'), findsOneWidget);
      expect(find.text('Member dashboard'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await access.close();
    },
  );

  testWidgets(
    'a new member without an access record reaches the member dashboard',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: RoleAccess(
            loadClaims: () async => {},
            accessChanges: Stream.value({}),
            member: const Text('Member dashboard'),
            admin: const Text('Admin workspace'),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Member dashboard'), findsOneWidget);
      expect(find.text('Admin workspace'), findsNothing);
    },
  );

  testWidgets(
    'access lookup errors fail closed rather than opening a dashboard',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: RoleAccess(
            loadClaims: () async => {'admin': true},
            accessChanges: Stream.error(Exception('offline')),
            member: const Text('Member dashboard'),
            admin: const Text('Admin workspace'),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.textContaining('Unable to check account access'),
        findsOneWidget,
      );
      expect(find.text('Admin workspace'), findsNothing);
      expect(find.text('Member dashboard'), findsNothing);
    },
  );
  test('admin requires both trusted claims and active server access', () {
    expect(
      hasAdminAccess({'admin': true}, {'role': 'admin', 'status': 'active'}),
      isTrue,
    );
    expect(hasAdminAccess({}, {'role': 'admin', 'status': 'active'}), isFalse);
    expect(
      hasAdminAccess({'admin': true}, {'role': 'user', 'status': 'active'}),
      isFalse,
    );
    expect(
      hasAdminAccess({'admin': true}, {'role': 'admin', 'status': 'suspended'}),
      isFalse,
    );
    expect(hasAdminAccess({'admin': true}, null), isFalse);
    expect(
      hasAdminAccess({'admin': 'true'}, {'role': 'admin', 'status': 'active'}),
      isFalse,
    );
    expect(hasAdminAccess(null, null), isFalse);
  });
}
