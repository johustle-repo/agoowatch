import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/app_store.dart';
import '../data/models.dart';
import 'graphics.dart';

// Colours from the AgooWatch logo. brand is a darker teal, so text on it stays readable.
const navy = Color(0xFF012A4C);
const teal = Color(0xFF0097A7);
const brand = Color(0xFF006876);
const sun = Color(0xFFF49401);
const mist = Color(0xFFEFF6F7);
const sky = Color(0xFFDCF1F5); // Matches the sky in assets/scene_normal.png.
const slate = Color(0xFF475569);
const routeBlue = Color(0xFF0F62C4);

Color statusColor(Status status) => switch (status.code) {
  'normal' || 'clear' => const Color(0xFF15803D),
  'alert' || 'potentially_unsafe' => const Color(0xFFB45309),
  'critical' || 'impassable' => const Color(0xFFB91C1C),
  _ => const Color(0xFF475569),
};

IconData statusIcon(Status status) => switch (status.code) {
  'normal' || 'clear' => Icons.check_circle,
  'alert' || 'potentially_unsafe' => Icons.warning_rounded,
  'critical' || 'impassable' => Icons.dangerous,
  _ => Icons.help,
};

/// The bare symbol, for use on an already coloured shape.
IconData statusGlyph(Status status) => switch (status.code) {
  'normal' || 'clear' => Icons.check_rounded,
  'alert' || 'potentially_unsafe' => Icons.priority_high_rounded,
  'critical' || 'impassable' => Icons.close_rounded,
  _ => Icons.question_mark_rounded,
};

/// Philippine time, whatever the phone's own time zone is.
String formatTime(DateTime? time) => time == null
    ? 'No data'
    : '${DateFormat('MMM d, y h:mm a').format(time.toUtc().add(const Duration(hours: 8)))} PHT';

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});
  final Status status;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: statusColor(status),
      borderRadius: BorderRadius.circular(7),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(statusIcon(status), size: 16, color: Colors.white),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            status.label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

class DemoTag extends StatelessWidget {
  const DemoTag({super.key});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: const Color(0xFFFAF5FF),
      border: Border.all(color: const Color(0xFF7E22CE)),
      borderRadius: BorderRadius.circular(5),
    ),
    child: const Text(
      'DEMO DATA',
      style: TextStyle(
        color: Color(0xFF581C87),
        fontSize: 11,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

/// Last update time, plus a warning when the data is not current.
class UpdateBar extends StatelessWidget {
  const UpdateBar({super.key});
  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final offline = store.error != null;
    final text = store.updatedAt == null
        ? (offline ? store.error! : 'Loading…')
        : offline
        ? '${store.error} Showing saved data from ${formatTime(store.updatedAt)}.'
              '${store.isOutdated ? ' It is too old to confirm that any place is safe.' : ''}'
        : 'Last updated ${formatTime(store.updatedAt)}';
    return Semantics(
      liveRegion: offline,
      child: Container(
        width: double.infinity,
        color: offline ? const Color(0xFFFEF3C7) : Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Icon(offline ? Icons.cloud_off : Icons.update, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }
}

/// Says plainly that demo content is not real.
class DemoNotice extends StatelessWidget {
  const DemoNotice(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: const Color(0xFFF3E8FF),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [const DemoTag(), Text(text)],
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 6),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: const TextStyle(
          color: navy,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

/// Shown when a list has nothing in it.
class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key, this.icon = Icons.notifications_none});
  final String text;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(icon, color: brand, size: 28),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
        ],
      ),
    ),
  );
}

class AlertCard extends StatelessWidget {
  const AlertCard(this.alert, {super.key});
  final FloodAlert alert;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatusDisc(
            color: alert.isActive
                ? statusColor(alert.level)
                : const Color(0xFF64748B),
            child: Icon(
              alert.isActive ? Icons.notifications_active : Icons.check,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(alert.title, style: itemTitle),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusBadge(alert.level),
                    if (alert.isDemo) const DemoTag(),
                    if (!alert.isActive) const Text('Resolved'),
                  ],
                ),
                const SizedBox(height: 8),
                Text(alert.message),
                const SizedBox(height: 8),
                Text(
                  '${alert.source == 'sensor' ? 'Automatic, from sensor data' : 'Published by an AgooWatch administrator'}. '
                  'Started ${formatTime(alert.startedAt)}'
                  '${alert.resolvedAt == null ? '' : ', resolved ${formatTime(alert.resolvedAt)}'}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

final bigButton = FilledButton.styleFrom(
  minimumSize: const Size.fromHeight(56),
  textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
);

const itemTitle = TextStyle(
  color: navy,
  fontSize: 17,
  fontWeight: FontWeight.w700,
);

class RoadTile extends StatelessWidget {
  const RoadTile(this.road, {super.key, required this.onTap});
  final Road road;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final status = StoreScope.of(context).shown(road.status);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              StatusDisc(color: statusColor(status), child: const RoadIcon()),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(road.name, style: itemTitle),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusBadge(status),
                        if (road.isDemo) const DemoTag(),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(road.reason),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
