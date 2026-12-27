import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../data/app_store.dart';
import '../data/models.dart';
import 'common.dart';
import 'graphics.dart';

/// The point a given fraction (0 to 1) of the way along a line.
LatLng pointAlong(List<LatLng> line, double fraction) {
  const distance = Distance(roundResult: false);
  final lengths = [
    for (var i = 1; i < line.length; i++) distance(line[i - 1], line[i]),
  ];
  var left = lengths.fold(0.0, (a, b) => a + b) * fraction;
  for (var i = 0; i < lengths.length; i++) {
    if (lengths[i] > 0 && left <= lengths[i]) {
      final t = left / lengths[i];
      final (a, b) = (line[i], line[i + 1]);
      return LatLng(
        a.latitude + (b.latitude - a.latitude) * t,
        a.longitude + (b.longitude - a.longitude) * t,
      );
    }
    left -= lengths[i];
  }
  return line.last;
}

/// Where to put a road's button so that no sensor marker covers it.
LatLng roadButtonPoint(List<LatLng> line, List<Sensor> sensors) {
  const distance = Distance(roundResult: false);
  var best = pointAlong(line, 0.5);
  var bestGap = -1.0;
  for (final fraction in const [0.5, 0.25, 0.75]) {
    final point = pointAlong(line, fraction);
    final gap = sensors.fold(
      double.infinity,
      (nearest, s) => math.min(nearest, distance(point, s.position)),
    );
    if (gap > bestGap) {
      best = point;
      bestGap = gap;
    }
  }
  return best;
}

class FloodMap extends StatelessWidget {
  const FloodMap({
    super.key,
    this.sensors = const [],
    this.roads = const [],
    this.routes = const [],
    this.onSensor,
    this.onRoad,
  });
  final List<Sensor> sensors;
  final List<Road> roads;
  final List<RouteOption> routes;
  final void Function(Sensor)? onSensor;
  final void Function(Road)? onRoad;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final points = [
      for (final sensor in sensors) sensor.position,
      for (final road in roads) ...road.geometry,
      for (final route in routes) ...route.geometry,
    ];
    return FlutterMap(
      options: MapOptions(
        initialCenter: const LatLng(16.322, 120.367),
        initialZoom: 14,
        initialCameraFit: points.isEmpty
            ? null
            : CameraFit.coordinates(
                coordinates: points,
                padding: const EdgeInsets.all(48),
                maxZoom: 16,
              ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'ph.agoowatch.agoowatch',
        ),
        PolylineLayer(
          polylines: [
            // White edges keep lines readable and separate the dashes. Drawn first.
            for (final route in routes)
              Polyline(
                points: route.geometry,
                color: Colors.white,
                strokeWidth: 12,
              ),
            for (final route in routes)
              Polyline(
                points: route.geometry,
                color: routeBlue,
                strokeWidth: 7,
              ),
            for (final road in roads)
              Polyline(
                points: road.geometry,
                color: Colors.white,
                strokeWidth: 12,
              ),
            for (final road in roads)
              Polyline(
                points: road.geometry,
                color: statusColor(store.shown(road.status)),
                strokeWidth: 7,
                // Dashes mean "affected", so colour is not the only signal.
                pattern: road.status.isAffected
                    ? StrokePattern.dashed(segments: const [12, 12])
                    : const StrokePattern.solid(),
              ),
          ],
        ),
        MarkerLayer(
          markers: [
            if (routes.isNotEmpty)
              for (final road in roads)
                for (final end in [road.geometry.first, road.geometry.last])
                  Marker(
                    point: end,
                    width: 20,
                    height: 20,
                    child: Semantics(
                      label: 'The detour joins the affected road here',
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: navy, width: 4),
                        ),
                      ),
                    ),
                  ),
            for (final road in roads)
              if (onRoad != null)
                Marker(
                  point: roadButtonPoint(road.geometry, sensors),
                  width: 48,
                  height: 48,
                  child: IconButton(
                    tooltip: '${road.name}, ${store.shown(road.status).label}',
                    padding: EdgeInsets.zero,
                    icon: Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: statusColor(store.shown(road.status)),
                          width: 3,
                        ),
                      ),
                      child: const RoadIcon(color: navy, size: 16),
                    ),
                    onPressed: () => onRoad!(road),
                  ),
                ),
            for (final sensor in sensors)
              Marker(
                point: sensor.position,
                width: 48,
                height: 50,
                alignment: Alignment.topCenter,
                child: Semantics(
                  button: true,
                  label: '${sensor.name}, ${store.shown(sensor.status).label}',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSensor?.call(sensor),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: MapPin(store.shown(sensor.status)),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const Align(
          alignment: Alignment.bottomRight,
          child: ColoredBox(
            color: Colors.white70,
            child: Padding(
              padding: EdgeInsets.all(4),
              child: Text(
                '© OpenStreetMap contributors',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
