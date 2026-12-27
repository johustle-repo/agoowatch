import 'dart:convert';

import 'package:agoowatch/data/api_client.dart';
import 'package:agoowatch/data/app_store.dart';
import 'package:agoowatch/data/models.dart';
import 'package:agoowatch/main.dart';
import 'package:agoowatch/widgets/flood_map.dart';
import 'package:agoowatch/widgets/graphics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemoryTokens implements TokenStorage {
  String? token;
  @override
  Future<String?> read() async => token;
  @override
  Future<void> write(String? value) async => token = value;
}

Map<String, dynamic> road(int id, String status, String label) => {
  'id': id,
  'name': 'Test road $id',
  'reason': 'Test reason',
  'geometry': [
    [16.3, 120.3],
    [16.31, 120.31],
  ],
  'status': status,
  'status_label': label,
  'evidence_at': '2026-01-01T00:00:00Z',
  'is_demo': true,
};

final sentReport = {
  'condition': 'caution',
  'note': 'Water on one lane',
  'reported_by': 'Colleague',
  'created_at': '2026-01-01T00:00:00Z',
  'road': {'id': 2, 'name': 'Reported road', 'is_demo': true},
};

final dashboard = {
  'sensors': [
    {
      'id': 1,
      'code': 'DEMO',
      'name': 'Test sensor',
      'latitude': 16.3,
      'longitude': 120,
      'status': 'normal',
      'status_label': 'Normal',
      'is_demo': true,
      'is_stale': false,
      'threshold': {'alert_level_cm': 50, 'critical_level_cm': 100},
      'latest_reading': {
        'water_level_cm': 12,
        'status': 'normal',
        'status_label': 'Normal',
        'recorded_at': '2026-01-01T00:00:00Z',
        'is_demo': true,
      },
    },
  ],
  'roads': [
    road(1, 'clear', 'No hazard detected'),
    road(2, 'potentially_unsafe', 'Potentially unsafe'),
  ],
  'active_alerts': [
    {
      'id': 9,
      'level': 'alert',
      'level_label': 'Alert',
      'source': 'manual',
      'title': 'Published alert',
      'message': 'Test message',
      'is_demo': true,
      'is_active': true,
      'started_at': '2026-01-01T00:00:00Z',
      'resolved_at': null,
    },
  ],
};

void main() {
  late MemoryTokens tokens;
  late bool online;
  late DateTime now;
  late List<http.Request> requests;
  late String role;

  AppStore build() => AppStore(
    tokens: tokens,
    clock: () => now,
    api: ApiClient(
      baseUrl: 'https://test/api/v1',
      client: MockClient((request) async {
        requests.add(request);
        if (!online) throw http.ClientException('offline');
        http.Response ok(Object data) => http.Response(
          jsonEncode({
            'data': data,
            'meta': {'current_page': 1, 'last_page': 1},
          }),
          200,
        );
        final path = request.url.path.replaceFirst('/api/v1/', '');
        return switch (path) {
          'dashboard' => ok(dashboard),
          'alerts' => ok(request.method == 'POST' ? {} : []),
          'roads/2' => ok({
            ...road(2, 'potentially_unsafe', 'Potentially unsafe'),
            'alternatives': {
              'state': 'none_verified',
              'message':
                  'No verified alternative route is available right now.',
              'routes': [],
            },
          }),
          'auth/login' =>
            jsonDecode(request.body)['password'] == 'right'
                ? ok({
                    'token': 'abc',
                    'user': {
                      'name': 'Responder',
                      'email': 'r@example.com',
                      'role': role,
                    },
                  })
                : http.Response('{"message":"Wrong login."}', 422),
          'roads/2/reports' => http.Response('{"data":{}}', 201),
          'auth/me' when request.headers['Authorization'] == 'Bearer abc' => ok(
            {'name': 'Tester', 'email': 't@example.com', 'role': role},
          ),
          'my/reports' => ok([sentReport]),
          'admin/overview' => ok({
            'tasks': [
              {'key': 'x', 'count': 2, 'title': 'Test task', 'detail': 'Do it'},
            ],
            'recent_reports': [sentReport],
          }),
          'alerts/9/resolve' => ok({}),
          'auth/logout' => http.Response('', 204),
          _ => http.Response('{"message":"Unauthenticated."}', 401),
        };
      }),
    ),
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    tokens = MemoryTokens();
    online = true;
    now = DateTime.utc(2026, 1, 1, 0, 5);
    requests = [];
    role = 'staff';
  });

  /// Stops polling before the framework checks for leftover timers.
  Future<void> close(WidgetTester tester, AppStore store) async {
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  }

  Future<AppStore> pumpApp(WidgetTester tester) async {
    final store = build();
    await store.start();
    await tester.pumpWidget(AgooWatchApp(store: store));
    await tester.pump();
    return store;
  }

  Future<void> menu(WidgetTester tester, String item) async {
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    final target = find.descendant(
      of: find.byType(Drawer),
      matching: find.text(item),
    );
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('the welcome page has no menu and is shown once', (tester) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final store = build();
    await store.start();
    await tester.pumpWidget(AgooWatchApp(store: store, showWelcome: true));
    await tester.pumpAndSettle();
    expect(find.byType(AppBar), findsNothing);
    await tester.ensureVisible(find.text('Staff sign in'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Staff sign in'));
    await tester.pumpAndSettle();
    expect(find.byType(AppBar), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Check conditions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check conditions'));
    await tester.pumpAndSettle();
    expect(find.text('Flood conditions'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getBool('welcomed'), isTrue);
    await close(tester, store);
  });

  test('a point along a line is measured by distance, not by vertex', () {
    const line = [LatLng(0, 0), LatLng(0, 1), LatLng(0, 1.1), LatLng(0, 4)];
    expect(pointAlong(line, 0.25).longitude, closeTo(1, 0.01));
    expect(pointAlong(line, 0).longitude, 0);
    expect(pointAlong(line, 1).longitude, closeTo(4, 0.01));
  });

  testWidgets('labels demo data and shows the last update in PHT', (
    tester,
  ) async {
    final store = await pumpApp(tester);
    expect(find.text('DEMO DATA'), findsWidgets);
    expect(
      find.textContaining('No live sensors are connected yet'),
      findsOneWidget,
    );
    expect(find.text('Last updated Jan 1, 2026 8:05 AM PHT'), findsOneWidget);
    await close(tester, store);
  });

  test(
    'offline data is kept, but old "safe" statuses become unknown',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final first = build();
      await first.start();
      first.dispose();

      online = false;
      now = now.add(const Duration(minutes: 30));
      final store = build();
      await store.start();
      expect(store.error, contains('Cannot reach the server'));
      expect(store.dashboard!.sensors, hasLength(1));
      expect(store.shown(store.dashboard!.sensors.first.status).code, 'normal');

      now = now.add(const Duration(hours: 1));
      expect(
        store.shown(store.dashboard!.sensors.first.status).code,
        'unknown',
      );
      expect(
        store.shown(store.dashboard!.roads[1].status).code,
        'potentially_unsafe',
      );
      store.dispose();
    },
  );

  test('a rejected login is forgotten, but being offline keeps it', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tokens.token = 'old';
    online = false;
    final offline = build();
    await offline.start();
    expect(tokens.token, 'old');
    offline.dispose();
    online = true;
    final store = build();
    await store.start();
    expect(tokens.token, isNull);
    store.dispose();
  });

  testWidgets('staff can sign in and report a road', (tester) async {
    final store = await pumpApp(tester);
    await menu(tester, 'Staff sign in');
    expect(find.byType(AppBar), findsNothing);
    await tester.ensureVisible(find.text('Sign in'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign in'));
    await tester.pump();
    expect(find.text('Enter your email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
    expect(requests.where((r) => r.url.path.endsWith('login')), isEmpty);
    await tester.enterText(find.byType(TextField).at(0), 'r@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'wrong');
    await tester.ensureVisible(find.text('Sign in'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Wrong login.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), 'right');
    await tester.ensureVisible(find.text('Sign in'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Signed in as Responder.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(tokens.token, 'abc');

    await menu(tester, 'Road conditions');
    await tester.tap(find.text('Test road 2'));
    await tester.pumpAndSettle();
    expect(
      find.text('No verified alternative route is available right now.'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('Report road condition'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Report road condition'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report road condition'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Impassable'));
    await tester.pump();
    await tester.tap(find.text('Submit report'));
    await tester.pumpAndSettle();
    final report = requests.lastWhere((r) => r.url.path.endsWith('/reports'));
    expect(jsonDecode(report.body), {'condition': 'impassable'});
    expect(report.headers['Authorization'], 'Bearer abc');
    expect(find.text('Road condition reported.'), findsOneWidget);
    await close(tester, store);
  });

  Future<void> reach(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      150,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }

  testWidgets('each role gets its own home page and menu', (tester) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final (name, home, hidden) in [
      ('public', 'Dashboard', ['My tasks', 'Overview']),
      ('staff', 'My tasks', ['Overview']),
      ('admin', 'Overview', ['My tasks']),
    ]) {
      role = name;
      tokens.token = 'abc';
      final store = await pumpApp(tester);
      await tester.pumpAndSettle();
      if (name == 'staff') {
        expect(find.text('Roads to check (1)'), findsOneWidget);
        await reach(tester, find.text('Reported road'));
      }
      if (name == 'admin') {
        await reach(tester, find.text('Test task'));
        await reach(tester, find.textContaining('Colleague'));
      }
      expect(tester.takeException(), isNull);
      await menu(tester, 'Live map');
      await menu(tester, home);
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      for (final label in hidden) {
        expect(find.text(label), findsNothing);
      }
      await close(tester, store);
    }
  });

  testWidgets('Back closes the menu, then goes home, then leaves', (
    tester,
  ) async {
    final store = await pumpApp(tester);
    await menu(tester, 'Live map');
    bool mayLeave() => tester
        .widget<PopScope>(find.byWidgetPredicate((w) => w is PopScope).first)
        .canPop;
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    expect(mayLeave(), isFalse);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsNothing);
    expect(mayLeave(), isFalse);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Flood conditions'), findsOneWidget);
    expect(mayLeave(), isTrue);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    expect(mayLeave(), isFalse);
    await close(tester, store);
  });

  testWidgets('responders report straight from their tasks', (tester) async {
    tokens.token = 'abc';
    final store = await pumpApp(tester);
    await tester.pumpAndSettle();
    await reach(tester, find.text('Report'));
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Caution').last);
    await tester.pump();
    await tester.tap(find.text('Submit report'));
    await tester.pumpAndSettle();
    expect(
      requests.where(
        (r) => r.method == 'POST' && r.url.path.endsWith('roads/2/reports'),
      ),
      hasLength(1),
    );
    await close(tester, store);
  });

  testWidgets('administrators publish and resolve alerts', (tester) async {
    role = 'admin';
    tokens.token = 'abc';
    final store = await pumpApp(tester);
    await tester.pumpAndSettle();
    Iterable<http.Request> posts() => requests.where((r) => r.method == 'POST');
    await tester.tap(find.text('Publish an alert'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish to everyone'));
    await tester.pumpAndSettle();
    expect(find.text('This cannot be empty.'), findsNWidgets(2));
    expect(posts(), isEmpty);
    await tester.enterText(find.byType(TextField).at(0), 'High water');
    await tester.enterText(find.byType(TextField).at(1), 'Avoid the river');
    await tester.tap(find.text('Publish to everyone'));
    await tester.pumpAndSettle();
    expect(jsonDecode(posts().single.body), {
      'level': 'alert',
      'title': 'High water',
      'message': 'Avoid the river',
    });
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await reach(tester, find.text('Resolve'));
    await tester.tap(find.text('Resolve'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resolve alert'));
    await tester.pumpAndSettle();
    expect(posts().last.url.path, endsWith('alerts/9/resolve'));
    await close(tester, store);
  });

  test('a flood switch reading has a label and no level', () {
    final reading = Reading.fromJson({
      'water_level_cm': null,
      'level_label': 'No flood',
      'status': 'normal',
      'status_label': 'Normal',
      'recorded_at': '2026-01-01T00:00:00Z',
    });
    expect(reading.level, isNull);
    expect(reading.label, 'No flood');
  });

  testWidgets('wide screens keep the menu open', (tester) async {
    tester.view.physicalSize = const Size(1000, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await pumpApp(tester);
    expect(find.byType(Drawer), findsOneWidget);
    expect(find.byTooltip('Open navigation menu'), findsNothing);
    await tester.scrollUntilVisible(
      find.byType(WaterGauge),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(tester.takeException(), isNull);
    await close(tester, store);
  });

  testWidgets('every page fits a small screen with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final store = await pumpApp(tester);
    for (final item in [
      'Live map',
      'Flood alerts',
      'Road conditions',
      'Dashboard',
    ]) {
      await menu(tester, item);
      expect(tester.takeException(), isNull);
      if (item == 'Live map') {
        expect(find.textContaining('not real conditions'), findsOneWidget);
      }
    }
    await close(tester, store);
  });
}
