import 'dart:async';
import 'dart:convert';

import 'package:flood_nav/data/osrm_routes.dart';
import 'package:flood_nav/data/route_search.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

class _Client extends MockClient {
  _Client() : super((_) async => http.Response('{}', 200));
  bool closed = false;
  @override
  void close() {
    closed = true;
    super.close();
  }
}

void main() {
  test(
    'cancellation releases the pending caller and closes its client',
    () async {
      final client = _Client();
      final search = RouteSearch(client: client);
      final pending = Completer<int>();
      final result = search.request((_) => pending.future);
      final assertion = expectLater(
        result,
        throwsA(isA<RouteSearchCancelled>()),
      );
      search.cancel();
      await assertion;
      expect(client.closed, isTrue);
      // A response arriving after cancellation must never become a usable result.
      pending.complete(42);
      await Future<void>.delayed(Duration.zero);
      expect(() => search.check(), throwsA(isA<RouteSearchCancelled>()));
    },
  );

  test('new route search runs independently of cancelled old work', () async {
    final oldSearch = RouteSearch();
    final pending = Completer<int>();
    final result = oldSearch.request((_) => pending.future);
    final assertion = expectLater(result, throwsA(isA<RouteSearchCancelled>()));
    oldSearch.cancel();
    final next = RouteSearch();
    expect(await next.request((_) async => 2), 2);
    await assertion;
    pending.complete(1);
    next.cancel();
  });

  test('request cap stops runaway detour loops', () async {
    final search = RouteSearch(maxRequests: 2);
    var calls = 0;
    Future<int> request(Duration _) async => ++calls;
    await search.request(request);
    await search.request(request);
    await expectLater(
      search.request(request),
      throwsA(isA<TimeoutException>()),
    );
    expect(calls, 2);
    search.cancel();
  });

  test('expired search does not issue a network request', () async {
    final search = RouteSearch(budget: Duration.zero);
    var called = false;
    await expectLater(
      search.request((_) async {
        called = true;
        return 1;
      }),
      throwsA(isA<TimeoutException>()),
    );
    expect(called, isFalse);
    search.cancel();
  });

  test('a stalled network response times out and permits cleanup', () async {
    final client = _Client();
    final search = RouteSearch(
      client: client,
      budget: const Duration(milliseconds: 50),
    );
    final pending = Completer<int>();
    await expectLater(
      search.request((_) => pending.future),
      throwsA(isA<TimeoutException>()),
    );
    search.cancel();
    pending.complete(1);
    expect(client.closed, isTrue);
  });

  test(
    'large road geometry can be cancelled during cooperative parsing',
    () async {
      final coordinates = List.generate(5000, (i) => [120 + i / 100000, 16.0]);
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'code': 'Ok',
            'routes': [
              {
                'geometry': {'type': 'LineString', 'coordinates': coordinates},
              },
            ],
          }),
          200,
        ),
      );
      final search = RouteSearch(client: client);
      var checks = 0;
      await expectLater(
        fetchRoadRoutes(
          const LatLng(16, 120),
          const LatLng(16, 120.05),
          client: client,
          checkActive: () {
            if (++checks == 3) search.cancel();
            search.check();
          },
        ),
        throwsA(isA<RouteSearchCancelled>()),
      );
      expect(checks, 3);
    },
  );

  test('CPU checkpoints allow queued UI work and cancellation', () async {
    final search = RouteSearch();
    Timer.run(search.cancel);
    await expectLater(search.yieldToUi(), throwsA(isA<RouteSearchCancelled>()));
  });
}
