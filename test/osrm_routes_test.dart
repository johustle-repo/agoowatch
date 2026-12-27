import 'dart:convert';

import 'package:flood_nav/data/osrm_routes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

void main() {
  const start = LatLng(16.04, 120.32);
  const end = LatLng(16.03, 120.36);
  const curve = [
    [120.3201, 16.0401],
    [120.325, 16.035],
    [120.33, 16.0301],
    [120.34, 16.03],
    [120.35, 16.032],
    [120.36, 16.03],
  ];
  String response(Object coordinates) => jsonEncode({
    'code': 'Ok',
    'routes': [
      {
        'geometry': {'type': 'LineString', 'coordinates': coordinates},
      },
    ],
  });

  test('full geometry retains every bend and road-snapped start', () async {
    final client = MockClient((request) async {
      expect(request.url.queryParameters['overview'], 'full');
      expect(request.url.queryParameters['geometries'], 'geojson');
      return http.Response(response(curve), 200);
    });
    final routes = await fetchRoadRoutes(start, end, client: client);
    expect(routes.single.map((p) => [p.longitude, p.latitude]), curve);
    expect(routes.single.first, isNot(start));
    client.close();
  });

  test('detour is one continuous request through the waypoint', () async {
    var calls = 0;
    final client = MockClient((request) async {
      calls++;
      expect(
        request.url.path,
        '/route/v1/driving/120.32,16.04;120.34,16.031;120.36,16.03',
      );
      expect(request.url.queryParameters['alternatives'], 'false');
      return http.Response(response(curve), 200);
    });
    final routes = await fetchRoadRoutes(
      start,
      end,
      via: const LatLng(16.031, 120.34),
      client: client,
    );
    expect(calls, 1);
    expect(routes.single.length, curve.length);
    expect(routes.single.map((p) => [p.longitude, p.latitude]), curve);
    client.close();
  });

  test(
    'invalid geometry is rejected rather than bridged with straight lines',
    () async {
      final client = MockClient(
        (_) async => http.Response(
          response([
            curve.first,
            ['invalid', 16.03],
            curve.last,
          ]),
          200,
        ),
      );
      expect(await fetchRoadRoutes(start, end, client: client), isEmpty);
      client.close();
    },
  );

  test('no route does not create a direct line between endpoints', () async {
    final client = MockClient(
      (_) async => http.Response('{"code":"NoRoute"}', 200),
    );
    expect(await fetchRoadRoutes(start, end, client: client), isEmpty);
    client.close();
  });
}
