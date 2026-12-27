import 'package:flutter/material.dart';

import '../data/app_store.dart';
import '../widgets/common.dart';
import '../widgets/flood_map.dart';
import '../widgets/graphics.dart';
import 'dashboard_screen.dart';
import 'road_screens.dart';

class MapScreen extends StatelessWidget {
  const MapScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final data = StoreScope.of(context).dashboard;
    return LayoutBuilder(
      builder: (context, box) => Column(
        children: [
          if (data != null &&
              (data.sensors.any((s) => s.isDemo) ||
                  data.roads.any((r) => r.isDemo)))
            const Padding(
              padding: EdgeInsets.all(8),
              child: DemoNotice('Simulated data, not real conditions.'),
            ),
          Expanded(
            child: FloodMap(
              // Rebuilds once when data first arrives so the camera fits it.
              key: ValueKey(data == null),
              sensors: data?.sensors ?? const [],
              roads: data?.roads ?? const [],
              onRoad: (road) => openRoad(context, road.id),
              onSensor: (sensor) => showModalBottomSheet<void>(
                context: context,
                showDragHandle: true,
                isScrollControlled: true,
                builder: (_) => SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: SizedBox(
                      width: double.infinity,
                      child: SensorCard(sensor),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Small screens with large text need the space for the map itself.
          if (box.maxHeight >= 420)
            Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  _key(
                    const Icon(Icons.place, color: navy, size: 20),
                    'Sensor',
                  ),
                  _key(const RoadIcon(color: navy, size: 18), 'Road'),
                  _key(_line(const Color(0xFF15803D)), 'No hazard detected'),
                  _key(
                    _line(const Color(0xFFB45309), dashed: true),
                    'Affected road',
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static Widget _key(Widget symbol, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      symbol,
      const SizedBox(width: 6),
      Flexible(child: Text(text)),
    ],
  );

  static Widget _line(Color color, {bool dashed = false}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < 3; i++)
        Container(
          width: 8,
          height: 6,
          margin: EdgeInsets.only(right: dashed ? 3 : 0),
          color: color,
        ),
    ],
  );
}
