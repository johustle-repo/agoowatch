import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Preserve every road vertex, including the routing engine's snapped endpoints.
Future<List<List<LatLng>>> fetchRoadRoutes(
  LatLng start,
  LatLng end, {
  LatLng? via,
  http.Client? client,
  Duration timeout = const Duration(seconds: 4),
  void Function()? checkActive,
}) async {
  final coordinates = [
    start,
    if (via != null) via,
    end,
  ].map((point) => '${point.longitude},${point.latitude}').join(';');
  final uri =
      Uri.https('router.project-osrm.org', '/route/v1/driving/$coordinates', {
        'overview': 'full',
        'geometries': 'geojson',
        'alternatives': via == null ? '3' : 'false',
        'steps': 'false',
      });
  final response = await (client == null ? http.get(uri) : client.get(uri))
      .timeout(timeout);
  checkActive?.call();
  if (response.statusCode != 200) return [];
  final body = jsonDecode(response.body);
  if (body is! Map || body['code'] != 'Ok' || body['routes'] is! List) {
    return [];
  }
  final routes = <List<LatLng>>[];
  for (final route in body['routes'] as List) {
    if (route is! Map || route['geometry'] is! Map) continue;
    final geometry = route['geometry'] as Map;
    final raw = geometry['coordinates'];
    if (geometry['type'] != 'LineString' || raw is! List) continue;
    final points = <LatLng>[];
    for (final coordinate in raw) {
      if (points.length % 512 == 0) {
        await Future<void>.delayed(Duration.zero);
        checkActive?.call();
      }
      if (coordinate is! List ||
          coordinate.length < 2 ||
          coordinate[0] is! num ||
          coordinate[1] is! num) {
        break;
      }
      final lng = (coordinate[0] as num).toDouble();
      final lat = (coordinate[1] as num).toDouble();
      if (!lat.isFinite || !lng.isFinite || lat.abs() > 90 || lng.abs() > 180) {
        break;
      }
      points.add(LatLng(lat, lng));
    }
    // Reject incomplete geometry instead of joining across missing coordinates.
    if (points.length == raw.length && points.length >= 2) routes.add(points);
  }
  return routes;
}
