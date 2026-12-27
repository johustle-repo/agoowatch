import 'package:flutter/material.dart';

import '../data/app_store.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import '../widgets/graphics.dart';
import 'road_screens.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final data = store.dashboard;
    if (data == null) {
      return Center(
        child: store.error == null
            ? const CircularProgressIndicator()
            : FilledButton(
                onPressed: store.refresh,
                child: const Text('Try again'),
              ),
      );
    }
    final hasDemo =
        data.sensors.any((s) => s.isDemo) || data.alerts.any((a) => a.isDemo);
    final affected = [
      for (final road in data.roads)
        if (road.status.isAffected) road,
    ];
    return RefreshIndicator(
      onRefresh: store.refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Overview(data),
          if (hasDemo) ...[
            const SizedBox(height: 10),
            const DemoNotice(
              'The readings below are simulated. These are not real conditions.',
            ),
          ],
          const SectionTitle('Needs attention'),
          if (data.alerts.isEmpty && affected.isEmpty)
            const EmptyNote('No active alerts or affected roads in AgooWatch.'),
          for (final alert in data.alerts) AlertCard(alert),
          for (final road in affected)
            RoadTile(road, onTap: () => openRoad(context, road.id)),
          const SectionTitle('Water levels'),
          if (data.sensors.isEmpty)
            const EmptyNote(
              'No sensors have been added.',
              icon: Icons.sensors_off,
            ),
          for (final sensor in data.sensors) SensorCard(sensor),
        ],
      ),
    );
  }
}

/// One plain sentence about live conditions. Demo data never affects it.
class _Overview extends StatelessWidget {
  const _Overview(this.data);
  final Dashboard data;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final codes = [
      for (final s in data.sensors)
        if (!s.isDemo) store.shown(s.status).code,
    ];
    final warnings =
        data.alerts.any((a) => !a.isDemo) ||
        data.roads.any((r) => !r.isDemo && r.status.isAffected);
    final (title, detail, scene) = switch (codes) {
      _ when codes.contains('critical') => (
        'Critical water level detected',
        'Avoid affected roads and follow local authorities.',
        'critical',
      ),
      _ when codes.contains('alert') || warnings => (
        'Take care: there are active warnings',
        'Check the alerts and roads before you travel.',
        'alert',
      ),
      [] => (
        'No live sensors are connected yet',
        'There are no real readings to show.',
        'unknown',
      ),
      _ when codes.any((c) => c != 'normal') => (
        'Some sensors have no current status',
        'AgooWatch cannot confirm conditions everywhere right now.',
        'unknown',
      ),
      _ => (
        'No hazard detected by live sensors',
        'Conditions can change quickly, so check again before you travel.',
        'normal',
      ),
    };
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Decorative: the text below says the same thing.
          Image.asset(
            'assets/scene_$scene.png',
            height: 150,
            fit: BoxFit.cover,
            alignment: Alignment.bottomCenter,
            excludeFromSemantics: true,
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: navy,
                    fontSize: 23,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(detail, style: const TextStyle(fontSize: 16)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SensorCard extends StatelessWidget {
  const SensorCard(this.sensor, {super.key});
  final Sensor sensor;
  @override
  Widget build(BuildContext context) {
    final reading = sensor.latest;
    final small = Theme.of(context).textTheme.bodySmall;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            WaterGauge(sensor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(sensor.name, style: itemTitle),
                  Text(
                    reading?.label ?? 'No readings yet',
                    style: const TextStyle(
                      color: navy,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      StatusBadge(StoreScope.of(context).shown(sensor.status)),
                      if (sensor.isDemo) const DemoTag(),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (reading != null)
                    Text(
                      '${formatTime(reading.recordedAt)}${sensor.isStale ? ' (out of date)' : ''}',
                      style: small,
                    ),
                  if (sensor.alertLevel != null && sensor.criticalLevel != null)
                    Text(
                      'Alert from ${sensor.alertLevel} cm, Critical from ${sensor.criticalLevel} cm',
                      style: small,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
