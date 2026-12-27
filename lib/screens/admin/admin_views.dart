import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

typedef AdminRecord = Map<String, dynamic>;
const adminInk = Color(0xFF14233F);
const adminMuted = Color(0xFF718099);
const adminBlue = Color(0xFF2878EB);
const adminTeal = Color(0xFF0C9C89);
const adminAmber = Color(0xFFBD7818);
const adminRed = Color(0xFFD75062);

String recordName(AdminRecord record) {
  for (final key in [
    'name',
    'siteName',
    'road',
    'displayName',
    'fullName',
    'email',
  ]) {
    final value = '${record[key] ?? ''}'.trim();
    if (value.isNotEmpty) return value;
  }
  return 'Unnamed record';
}

String roadCondition(AdminRecord record) {
  final value =
      '${record['floodLevel'] ?? record['flood_status'] ?? record['status'] ?? record['level'] ?? ''}'
          .toUpperCase()
          .replaceAll('_', ' ');
  if ([
    'CRITICAL',
    'DANGER',
    'RED',
    'NOT PASSABLE',
    'NOTPASSABLE',
    'CLOSED',
    'FLOODED',
  ].any(value.contains)) {
    return 'Restricted';
  }
  if (['WARNING', 'CAUTION', 'YELLOW', 'ORANGE', 'ALERT'].any(value.contains)) {
    return 'Caution';
  }
  if (['NORMAL', 'SAFE', 'GREEN', 'PASSABLE'].contains(value)) {
    return 'Passable';
  }
  return 'Not reported';
}

Color conditionColor(String value) => switch (value.toLowerCase()) {
  'active' || 'approved' || 'passable' => adminTeal,
  'pending' || 'caution' || 'unverified' => adminAmber,
  'suspended' || 'rejected' || 'restricted' => adminRed,
  'admin' => adminBlue,
  _ => adminMuted,
};

DateTime? adminDate(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is num && value.isFinite) {
    final ms = value.abs() < 100000000000 ? value * 1000 : value;
    if (ms.abs() > 8640000000000000) return null;
    return DateTime.fromMillisecondsSinceEpoch(ms.round());
  }
  return DateTime.tryParse('$value');
}

String recordTime(Object? value) {
  final time = adminDate(value);
  return time == null
      ? 'Not recorded'
      : DateFormat(
          'MMM d, y · h:mm a',
        ).format(time.toUtc().add(const Duration(hours: 8)));
}

class AdminBadge extends StatelessWidget {
  const AdminBadge(this.label, {super.key, this.color});
  final String label;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final tone = color ?? conditionColor(label);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label.isEmpty
                  ? 'Unknown'
                  : '${label[0].toUpperCase()}${label.substring(1)}',
              style: TextStyle(
                fontFamily: 'Roboto',
                color: tone,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AdminHero extends StatelessWidget {
  const AdminHero({super.key, required this.onMap, required this.onReports});
  final VoidCallback onMap, onReports;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF10284F), Color(0xFF153E66), Color(0xFF116D79)],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _NetworkPainter()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(28),
            child: LayoutBuilder(
              builder: (context, box) => Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.shield_outlined,
                              size: 16,
                              color: Color(0xFF75DECE),
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'AGOOWATCH / ADMINISTRATION',
                                style: TextStyle(
                                  fontFamily: 'Roboto',
                                  color: Color(0xFF9CDDD9),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.6,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'A clearer view.\nA safer community.',
                          style: TextStyle(
                            fontFamily: 'Roboto',
                            fontSize: box.maxWidth > 650 ? 34 : 27,
                            height: 1.12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: -.8,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const SizedBox(
                          width: 460,
                          child: Text(
                            'Monitor road conditions, review community reports, and coordinate the people behind AgooWatch.',
                            style: TextStyle(
                              fontFamily: 'Roboto',
                              color: Color(0xFFBFCDDF),
                              height: 1.6,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            FilledButton.icon(
                              onPressed: onReports,
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                textStyle: const TextStyle(
                                  fontFamily: 'Roboto',
                                  fontWeight: FontWeight.w600,
                                ),
                                foregroundColor: adminInk,
                                minimumSize: const Size(0, 44),
                              ),
                              icon: const Icon(
                                Icons.fact_check_outlined,
                                size: 17,
                              ),
                              label: const Text('Review reports'),
                            ),
                            OutlinedButton.icon(
                              onPressed: onMap,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(
                                  color: Color(0xFF6F97AA),
                                ),
                                minimumSize: const Size(0, 44),
                              ),
                              icon: const Icon(Icons.map_outlined, size: 17),
                              label: const Text('Open live map'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (box.maxWidth > 850)
                    const SizedBox(
                      width: 245,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Icon(
                            Icons.hub_outlined,
                            color: Color(0xFF9AE7DD),
                            size: 54,
                          ),
                          SizedBox(height: 16),
                          Text(
                            'COMMUNITY OPERATIONS',
                            style: TextStyle(
                              fontFamily: 'Roboto',
                              color: Colors.white70,
                              fontSize: 9,
                              letterSpacing: 1.5,
                            ),
                          ),
                          SizedBox(height: 7),
                          Text(
                            'Observe. Review. Respond.',
                            style: TextStyle(
                              fontFamily: 'Roboto',
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _NetworkPainter extends CustomPainter {
  const _NetworkPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: .055);
    for (int i = 0; i < 7; i++) {
      canvas.drawCircle(
        Offset(size.width * .96, size.height * .1),
        70 + i * 43,
        paint,
      );
    }
    final path = Path()
      ..moveTo(size.width * .52, size.height * 1.2)
      ..cubicTo(
        size.width * .64,
        size.height * .28,
        size.width * .8,
        size.height * .94,
        size.width * 1.04,
        size.height * .33,
      );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 28
        ..color = Colors.white.withValues(alpha: .025),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFF5CE0C5).withValues(alpha: .16),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class AdminSectionTabs extends StatelessWidget {
  const AdminSectionTabs({
    super.key,
    required this.selected,
    required this.onSelect,
  });
  final int selected;
  final ValueChanged<int> onSelect;
  static const labels = [
    'Overview',
    'User management',
    'Report management',
    'Road overview',
    'Advisories',
    'Activity log',
  ];
  static const icons = [
    Icons.grid_view_rounded,
    Icons.people_outline,
    Icons.assignment_outlined,
    Icons.alt_route_rounded,
    Icons.campaign_outlined,
    Icons.history_rounded,
  ];
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: const Color(0xFFE2E8F0)),
    ),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List.generate(
          labels.length,
          (i) => Padding(
            padding: const EdgeInsets.only(right: 4),
            child: TextButton.icon(
              onPressed: () => onSelect(i),
              icon: Icon(icons[i], size: 17),
              label: Text(labels[i]),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 17,
                ),
                backgroundColor: selected == i
                    ? const Color(0xFFEDF4FF)
                    : Colors.transparent,
                foregroundColor: selected == i ? adminBlue : adminMuted,
                textStyle: const TextStyle(
                  fontFamily: 'Roboto',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class AdminSurface extends StatelessWidget {
  const AdminSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFE2E8F0)),
      boxShadow: [
        BoxShadow(
          color: adminInk.withValues(alpha: .025),
          blurRadius: 20,
          offset: const Offset(0, 7),
        ),
      ],
    ),
    child: child,
  );
}

class AdminHeading extends StatelessWidget {
  const AdminHeading(this.title, this.subtitle, {super.key, this.action});
  final String title, subtitle;
  final Widget? action;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final text = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'Roboto',
              color: adminInk,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: -.4,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            style: const TextStyle(
              fontFamily: 'Roboto',
              color: adminMuted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      );
      if (box.maxWidth < 600) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            text,
            if (action != null) ...[const SizedBox(height: 12), action!],
          ],
        );
      }
      return Row(
        children: [
          Expanded(child: text),
          if (action != null) ...[const SizedBox(width: 16), action!],
        ],
      );
    },
  );
}

class AdminEmpty extends StatelessWidget {
  const AdminEmpty(
    this.title,
    this.message, {
    super.key,
    this.icon = Icons.inbox_outlined,
  });
  final String title, message;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 12),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F5FB),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(icon, color: adminBlue, size: 28),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'Roboto',
              color: adminInk,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Roboto',
              color: adminMuted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    ),
  );
}

class AdminMetricGrid extends StatelessWidget {
  const AdminMetricGrid({super.key, required this.items});
  final List<
    ({String label, String value, String hint, IconData icon, Color color})
  >
  items;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth >= 900
          ? 4
          : box.maxWidth >= 320
          ? 2
          : 1;
      final width = (box.maxWidth - 14 * (columns - 1)) / columns;
      final cards = items
          .map(
            (item) => SizedBox(
              width: width,
              child: AdminSurface(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: item.color.withValues(alpha: .08),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(item.icon, color: item.color, size: 20),
                        ),
                        const Spacer(),
                        Icon(
                          Icons.north_east_rounded,
                          size: 15,
                          color: adminMuted.withValues(alpha: .5),
                        ),
                      ],
                    ),
                    const SizedBox(height: 17),
                    Text(
                      item.value,
                      style: const TextStyle(
                        fontFamily: 'Roboto',
                        fontSize: 30,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        color: adminInk,
                        letterSpacing: -1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.label,
                      style: const TextStyle(
                        fontFamily: 'Roboto',
                        fontWeight: FontWeight.w600,
                        color: adminInk,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      item.hint,
                      style: const TextStyle(
                        fontFamily: 'Roboto',
                        fontSize: 11,
                        color: adminMuted,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
          .toList();
      return Column(
        children: [
          for (var start = 0; start < cards.length; start += columns)
            Padding(
              padding: EdgeInsets.only(
                bottom: start + columns < cards.length ? 14 : 0,
              ),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (
                      var index = start;
                      index < math.min(start + columns, cards.length);
                      index++
                    ) ...[
                      if (index > start) const SizedBox(width: 14),
                      cards[index],
                    ],
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

class AdminOverviewView extends StatelessWidget {
  const AdminOverviewView({
    super.key,
    required this.reports,
    required this.roads,
    required this.userCount,
    required this.onSection,
    required this.onDevices,
  });
  final List<AdminRecord> reports, roads;
  final int? userCount;
  final ValueChanged<int> onSection;
  final VoidCallback onDevices;
  @override
  Widget build(BuildContext context) {
    final pending =
        reports
            .where((r) => (r['reviewStatus'] ?? 'pending') == 'pending')
            .toList()
          ..sort(
            (a, b) => (adminDate(b['ts']) ?? DateTime(1970)).compareTo(
              adminDate(a['ts']) ?? DateTime(1970),
            ),
          );
    final restricted = roads
        .where((r) => roadCondition(r) == 'Restricted')
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AdminHeading(
          'Operations at a glance',
          'A shared view of your people, reports, and monitored roads.',
        ),
        const SizedBox(height: 18),
        AdminMetricGrid(
          items: [
            (
              label: 'Accounts loaded',
              value: userCount?.toString() ?? '—',
              hint: 'Current user directory',
              icon: Icons.people_outline,
              color: adminBlue,
            ),
            (
              label: 'Recent reports',
              value: '${reports.length}',
              hint: 'Latest 100 submissions',
              icon: Icons.assignment_outlined,
              color: const Color(0xFF7963CF),
            ),
            (
              label: 'Awaiting review',
              value: '${pending.length}',
              hint: 'Reports needing a decision',
              icon: Icons.pending_actions_outlined,
              color: adminAmber,
            ),
            (
              label: 'Restricted locations',
              value: '$restricted',
              hint: 'Reported critical conditions',
              icon: Icons.wrong_location_outlined,
              color: adminRed,
            ),
          ],
        ),
        const SizedBox(height: 22),
        LayoutBuilder(
          builder: (context, box) {
            final roadPanel = AdminSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AdminHeading(
                    'Road condition overview',
                    'Classifications from monitored sites and segments.',
                    action: TextButton(
                      onPressed: () => onSection(3),
                      child: const Text('View roads'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  RoadDistribution(roads: roads),
                ],
              ),
            );
            final queue = AdminSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AdminHeading(
                    'Review queue',
                    'Community observations awaiting your review.',
                    action: AdminBadge(
                      '${pending.length} pending',
                      color: adminAmber,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (pending.isEmpty)
                    const AdminEmpty(
                      'You’re up to date',
                      'New community reports will appear here.',
                      icon: Icons.task_alt,
                    )
                  else
                    ...pending
                        .take(3)
                        .map(
                          (r) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: adminAmber.withValues(alpha: .08),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.assignment_outlined,
                                    color: adminAmber,
                                    size: 19,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        recordName(r),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: 'Roboto',
                                          fontWeight: FontWeight.w600,
                                          color: adminInk,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        recordTime(r['ts']),
                                        style: const TextStyle(
                                          fontFamily: 'Roboto',
                                          color: adminMuted,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Review report queue',
                                  onPressed: () => onSection(2),
                                  icon: const Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 18,
                                    color: adminBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () => onSection(2),
                    child: const Text('Open report management'),
                  ),
                ],
              ),
            );
            if (box.maxWidth < 850) {
              return Column(
                children: [roadPanel, const SizedBox(height: 18), queue],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 6, child: roadPanel),
                const SizedBox(width: 18),
                Expanded(flex: 5, child: queue),
              ],
            );
          },
        ),
        const SizedBox(height: 22),
        const AdminHeading(
          'Your workspace',
          'Move from an observation to the next action.',
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, box) {
            final columns = box.maxWidth >= 850 ? 3 : 1;
            final w = (box.maxWidth - (columns - 1) * 14) / columns;
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                _shortcut(
                  w,
                  'User management',
                  'Manage membership and account access.',
                  Icons.people_outline,
                  adminBlue,
                  () => onSection(1),
                ),
                _shortcut(
                  w,
                  'Community advisories',
                  'Keep residents informed of changing conditions.',
                  Icons.campaign_outlined,
                  adminTeal,
                  () => onSection(4),
                ),
                _shortcut(
                  w,
                  'Station health',
                  'Inspect readings, GPS, and update timestamps.',
                  Icons.sensors_rounded,
                  const Color(0xFF7963CF),
                  onDevices,
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _shortcut(
    double width,
    String title,
    String description,
    IconData icon,
    Color color,
    VoidCallback tap,
  ) => SizedBox(
    width: width,
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: tap,
        borderRadius: BorderRadius.circular(20),
        child: AdminSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(height: 15),
              Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Roboto',
                  fontWeight: FontWeight.w700,
                  color: adminInk,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                description,
                style: const TextStyle(
                  fontFamily: 'Roboto',
                  fontSize: 12,
                  height: 1.5,
                  color: adminMuted,
                ),
              ),
              const SizedBox(height: 15),
              Icon(Icons.arrow_forward_rounded, size: 18, color: color),
            ],
          ),
        ),
      ),
    ),
  );
}

class RoadDistribution extends StatelessWidget {
  const RoadDistribution({super.key, required this.roads});
  final List<AdminRecord> roads;
  @override
  Widget build(BuildContext context) {
    final counts = {
      for (final s in ['Passable', 'Caution', 'Restricted', 'Not reported'])
        s: roads.where((r) => roadCondition(r) == s).length,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${roads.length}',
              style: const TextStyle(
                fontFamily: 'Roboto',
                fontSize: 40,
                fontWeight: FontWeight.w700,
                color: adminInk,
                height: 1,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Text(
                  'monitored locations',
                  style: TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 12,
                    color: adminMuted,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 10,
            child: roads.isEmpty
                ? const ColoredBox(color: Color(0xFFEEF2F7))
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: counts.entries
                        .where((e) => e.value > 0)
                        .map(
                          (e) => Expanded(
                            flex: e.value,
                            child: ColoredBox(color: conditionColor(e.key)),
                          ),
                        )
                        .toList(),
                  ),
          ),
        ),
        const SizedBox(height: 20),
        ...counts.entries.map(
          (entry) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: conditionColor(entry.key),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    entry.key,
                    style: const TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: 12,
                      color: adminMuted,
                    ),
                  ),
                ),
                Text(
                  '${entry.value}',
                  style: const TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: adminInk,
                  ),
                ),
                const SizedBox(width: 18),
                SizedBox(
                  width: 38,
                  child: Text(
                    roads.isEmpty
                        ? '—'
                        : '${(entry.value / roads.length * 100).round()}%',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: 11,
                      color: adminMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F8FC),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            roads.isEmpty
                ? 'Add a monitored site or road segment to start your road overview.'
                : 'Reported status is not a guarantee of current road safety. Check update times before making a decision.',
            style: const TextStyle(
              fontFamily: 'Roboto',
              fontSize: 11,
              color: adminMuted,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}

class AdminUsersView extends StatefulWidget {
  const AdminUsersView({
    super.key,
    required this.users,
    required this.loading,
    required this.readOnly,
    required this.profileSource,
    required this.currentUid,
    required this.onRefresh,
    required this.onChange,
    this.onMore,
  });
  final List<AdminRecord> users;
  final bool loading, readOnly, profileSource;
  final String currentUid;
  final VoidCallback onRefresh;
  final VoidCallback? onMore;
  final void Function(AdminRecord user, bool changeRole) onChange;
  @override
  State<AdminUsersView> createState() => _AdminUsersViewState();
}

class _AdminUsersViewState extends State<AdminUsersView> {
  String _search = '', _role = 'All roles', _status = 'All statuses';
  @override
  Widget build(BuildContext context) {
    final filtered =
        widget.users
            .where(
              (u) =>
                  '${recordName(u)} ${u['email']}'.toLowerCase().contains(
                    _search,
                  ) &&
                  (_role == 'All roles' || u['role'] == _role.toLowerCase()) &&
                  (_status == 'All statuses' ||
                      u['status'] == _status.toLowerCase()),
            )
            .toList()
          ..sort((a, b) => recordName(a).compareTo(recordName(b)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminHeading(
          'User management',
          'Your community directory and account access controls.',
          action: OutlinedButton.icon(
            onPressed: widget.loading ? null : widget.onRefresh,
            icon: const Icon(Icons.refresh, size: 17),
            label: const Text('Refresh directory'),
          ),
        ),
        const SizedBox(height: 18),
        AdminMetricGrid(
          items: [
            (
              label: 'Directory accounts',
              value: '${widget.users.length}',
              hint: widget.profileSource
                  ? 'Up to 100 profile records'
                  : 'Loaded authentication accounts',
              icon: Icons.people_outline,
              color: adminBlue,
            ),
            (
              label: 'Active accounts',
              value:
                  '${widget.users.where((u) => u['status'] == 'active').length}',
              hint: 'Within this directory',
              icon: Icons.person_outline,
              color: adminTeal,
            ),
            (
              label: 'Administrators',
              value:
                  '${widget.users.where((u) => u['role'] == 'admin').length}',
              hint: widget.profileSource
                  ? 'Stored profile role'
                  : 'Assigned administrator role',
              icon: Icons.admin_panel_settings_outlined,
              color: const Color(0xFF7963CF),
            ),
            (
              label: 'Suspended accounts',
              value:
                  '${widget.users.where((u) => u['status'] == 'suspended').length}',
              hint: 'Within this directory',
              icon: Icons.person_off_outlined,
              color: adminRed,
            ),
          ],
        ),
        const SizedBox(height: 20),
        AdminSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminHeading(
                'Community directory',
                widget.profileSource
                    ? 'Profile records · read-only until account services reconnect'
                    : 'Search loaded accounts and manage their access.',
                action: AdminBadge(
                  '${filtered.length} shown',
                  color: adminBlue,
                ),
              ),
              const SizedBox(height: 18),
              _Filters(
                searchLabel: 'Search name or email',
                onSearch: (s) => setState(() => _search = s.toLowerCase()),
                filters: [
                  _dropdown('Role', _role, [
                    'All roles',
                    'Admin',
                    'User',
                  ], (s) => setState(() => _role = s)),
                  _dropdown('Account status', _status, [
                    'All statuses',
                    'Active',
                    'Suspended',
                  ], (s) => setState(() => _status = s)),
                ],
              ),
              const SizedBox(height: 16),
              if (widget.loading) const LinearProgressIndicator(),
              if (filtered.isEmpty && !widget.loading)
                const AdminEmpty(
                  'No matching accounts',
                  'Try a different name, email, role, or account status.',
                  icon: Icons.person_search_outlined,
                ),
              LayoutBuilder(
                builder: (context, box) {
                  if (box.maxWidth < 850) {
                    return Column(
                      children: filtered.map((u) => _mobileUser(u)).toList(),
                    );
                  }
                  return SizedBox(
                    width: double.infinity,
                    child: DataTable(
                      horizontalMargin: 0,
                      columnSpacing: 20,
                      headingRowHeight: 46,
                      dataRowMinHeight: 74,
                      dataRowMaxHeight: 90,
                      headingRowColor: const WidgetStatePropertyAll(
                        Color(0xFFF7F9FC),
                      ),
                      columns: const [
                        DataColumn(label: Text('ACCOUNT')),
                        DataColumn(label: Text('ROLE')),
                        DataColumn(label: Text('STATUS')),
                        DataColumn(label: Text('VERIFICATION')),
                        DataColumn(label: Text('')),
                      ],
                      rows: filtered
                          .map(
                            (u) => DataRow(
                              cells: [
                                DataCell(
                                  SizedBox(
                                    width: math.min(320, box.maxWidth * .35),
                                    child: _identity(u),
                                  ),
                                ),
                                DataCell(AdminBadge('${u['role'] ?? 'user'}')),
                                DataCell(
                                  AdminBadge('${u['status'] ?? 'active'}'),
                                ),
                                DataCell(
                                  Text(
                                    u['emailVerified'] == true
                                        ? 'Verified'
                                        : 'Not verified',
                                    style: TextStyle(
                                      fontFamily: 'Roboto',
                                      fontSize: 12,
                                      color: u['emailVerified'] == true
                                          ? adminTeal
                                          : adminMuted,
                                    ),
                                  ),
                                ),
                                DataCell(_userMenu(u)),
                              ],
                            ),
                          )
                          .toList(),
                    ),
                  );
                },
              ),
              const Divider(height: 28),
              Text(
                '${filtered.length} of ${widget.users.length} loaded accounts · Search applies to loaded records.',
                style: const TextStyle(
                  fontFamily: 'Roboto',
                  fontSize: 11,
                  color: adminMuted,
                ),
              ),
              if (widget.onMore != null)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: OutlinedButton(
                    onPressed: widget.loading ? null : widget.onMore,
                    child: const Text('Load more accounts'),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _identity(AdminRecord u) => Row(
    children: [
      CircleAvatar(
        radius: 18,
        backgroundColor: adminBlue.withValues(alpha: .09),
        foregroundColor: adminBlue,
        child: Text(
          recordName(u).characters.first.toUpperCase(),
          style: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      const SizedBox(width: 11),
      Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              recordName(u),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Roboto',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: adminInk,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${u['email'] ?? 'No email'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Roboto',
                fontSize: 11,
                color: adminMuted,
              ),
            ),
          ],
        ),
      ),
    ],
  );
  Widget _mobileUser(AdminRecord u) => Container(
    padding: const EdgeInsets.symmetric(vertical: 16),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: Color(0xFFEDF1F6))),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _identity(u)),
            _userMenu(u),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            AdminBadge('${u['role'] ?? 'user'}'),
            AdminBadge('${u['status'] ?? 'active'}'),
            AdminBadge(
              u['emailVerified'] == true ? 'Verified' : 'Unverified',
              color: u['emailVerified'] == true ? adminTeal : adminMuted,
            ),
          ],
        ),
      ],
    ),
  );
  Widget _userMenu(AdminRecord u) {
    final protected = u['uid'] == widget.currentUid || u['protected'] == true;
    return PopupMenuButton<String>(
      tooltip: 'Manage ${recordName(u)}',
      onSelected: (action) {
        if (action == 'details') {
          _showUser(u);
        } else {
          widget.onChange(u, action == 'role');
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: 'details',
          child: Text('View account details'),
        ),
        PopupMenuItem(
          value: 'role',
          enabled: !widget.readOnly && !protected,
          child: Text(
            u['role'] == 'admin' ? 'Change to member' : 'Make administrator',
          ),
        ),
        PopupMenuItem(
          value: 'status',
          enabled: !widget.readOnly && !protected,
          child: Text(
            u['status'] == 'suspended' ? 'Restore access' : 'Suspend account',
          ),
        ),
      ],
      icon: const Icon(Icons.more_horiz, color: adminMuted),
    );
  }

  void _showUser(AdminRecord u) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(recordName(u)),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _detail('Email', '${u['email'] ?? 'Not recorded'}'),
              _detail('User ID', '${u['uid']}'),
              _detail(
                'Access',
                '${u['role'] ?? 'user'} / ${u['status'] ?? 'active'}',
              ),
              _detail(
                'Created',
                u['createdAt'] is Timestamp || u['createdAt'] is num
                    ? recordTime(u['createdAt'])
                    : '${u['createdAt'] ?? 'Not recorded'}',
              ),
              _detail(
                'Last sign-in',
                '${u['lastSignIn'] ?? 'Not available from profile records'}',
              ),
              if (widget.profileSource)
                const Text(
                  'Profile data is shown while account services are unavailable.',
                  style: TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 12,
                    color: adminMuted,
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

class AdminReportsView extends StatefulWidget {
  const AdminReportsView({
    super.key,
    required this.reports,
    required this.readOnly,
    required this.onReview,
    required this.onPublish,
  });
  final List<AdminRecord> reports;
  final bool readOnly;
  final void Function(AdminRecord, String) onReview;
  final ValueChanged<AdminRecord> onPublish;
  @override
  State<AdminReportsView> createState() => _AdminReportsViewState();
}

class _AdminReportsViewState extends State<AdminReportsView> {
  String _search = '', _review = 'All reviews', _condition = 'All conditions';
  @override
  Widget build(BuildContext context) {
    final filtered =
        widget.reports
            .where(
              (r) =>
                  '${recordName(r)} ${r['note'] ?? ''}'.toLowerCase().contains(
                    _search,
                  ) &&
                  (_review == 'All reviews' ||
                      (r['reviewStatus'] ?? 'pending') ==
                          _review.toLowerCase()) &&
                  (_condition == 'All conditions' ||
                      roadCondition(r) == _condition),
            )
            .toList()
          ..sort(
            (a, b) => (adminDate(b['ts']) ?? DateTime(1970)).compareTo(
              adminDate(a['ts']) ?? DateTime(1970),
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AdminHeading(
          'Report management',
          'Turn community observations into reviewed, actionable information.',
        ),
        const SizedBox(height: 18),
        AdminMetricGrid(
          items: [
            (
              label: 'Recent submissions',
              value: '${widget.reports.length}',
              hint: 'Latest 100 reports',
              icon: Icons.assignment_outlined,
              color: adminBlue,
            ),
            (
              label: 'Pending review',
              value:
                  '${widget.reports.where((r) => (r['reviewStatus'] ?? 'pending') == 'pending').length}',
              hint: 'Awaiting an administrator',
              icon: Icons.pending_actions,
              color: adminAmber,
            ),
            (
              label: 'Approved reports',
              value:
                  '${widget.reports.where((r) => r['reviewStatus'] == 'approved').length}',
              hint: 'Reviewed observations',
              icon: Icons.task_alt,
              color: adminTeal,
            ),
            (
              label: 'Rejected reports',
              value:
                  '${widget.reports.where((r) => r['reviewStatus'] == 'rejected').length}',
              hint: 'Review notes remain visible',
              icon: Icons.block_outlined,
              color: adminRed,
            ),
          ],
        ),
        const SizedBox(height: 20),
        AdminSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminHeading(
                'Community report inbox',
                'Newest first · All timestamps in Philippine time.',
                action: AdminBadge(
                  '${filtered.length} reports',
                  color: adminBlue,
                ),
              ),
              const SizedBox(height: 18),
              _Filters(
                searchLabel: 'Search road or report note',
                onSearch: (s) => setState(() => _search = s.toLowerCase()),
                filters: [
                  _dropdown('Review status', _review, [
                    'All reviews',
                    'Pending',
                    'Approved',
                    'Rejected',
                  ], (s) => setState(() => _review = s)),
                  _dropdown(
                    'Road condition',
                    _condition,
                    [
                      'All conditions',
                      'Passable',
                      'Caution',
                      'Restricted',
                      'Not reported',
                    ],
                    (s) => setState(() => _condition = s),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (filtered.isEmpty)
                const AdminEmpty(
                  'No reports match this view',
                  'New reports appear here automatically. Try clearing your filters.',
                  icon: Icons.fact_check_outlined,
                ),
              ...filtered.map((r) => _reportCard(r)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _reportCard(AdminRecord r) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(
      border: Border.all(color: const Color(0xFFE5EAF2)),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: conditionColor(roadCondition(r)).withValues(alpha: .08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.report_outlined,
                color: conditionColor(roadCondition(r)),
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    recordName(r),
                    style: const TextStyle(
                      fontFamily: 'Roboto',
                      fontWeight: FontWeight.w700,
                      color: adminInk,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    recordTime(r['ts']),
                    style: const TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: 11,
                      color: adminMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          '${r['note'] ?? ''}'.trim().isEmpty
              ? 'No additional details provided.'
              : '${r['note']}',
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 13,
            color: adminMuted,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 13),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            AdminBadge(roadCondition(r)),
            AdminBadge('${r['reviewStatus'] ?? 'pending'}'),
            if ('${r['imageUrl'] ?? ''}'.startsWith('https://'))
              const AdminBadge('Photo attached', color: adminBlue),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            TextButton.icon(
              onPressed: () => _showReport(r),
              icon: const Icon(Icons.open_in_new, size: 15),
              label: const Text('View details'),
            ),
            TextButton(
              onPressed: widget.readOnly
                  ? null
                  : () => widget.onReview(r, 'approved'),
              child: const Text('Approve'),
            ),
            TextButton(
              onPressed: widget.readOnly
                  ? null
                  : () => widget.onReview(r, 'rejected'),
              child: const Text('Reject'),
            ),
            if ((r['reviewStatus'] ?? 'pending') != 'pending')
              TextButton(
                onPressed: widget.readOnly
                    ? null
                    : () => widget.onReview(r, 'pending'),
                child: const Text('Reopen'),
              ),
            if (r['reviewStatus'] == 'approved' && r['status'] == 'NOTPASSABLE')
              OutlinedButton.icon(
                onPressed: widget.readOnly ? null : () => widget.onPublish(r),
                icon: const Icon(Icons.add_location_alt_outlined, size: 16),
                label: const Text('Publish hazard'),
              ),
          ],
        ),
      ],
    ),
  );
  void _showReport(AdminRecord r) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(recordName(r)),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${r['note'] ?? 'No note'}',
                style: const TextStyle(fontFamily: 'Roboto', height: 1.6),
              ),
              const SizedBox(height: 16),
              if ('${r['imageUrl'] ?? ''}'.startsWith('https://'))
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    '${r['imageUrl']}',
                    height: 220,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const Text('Photo unavailable'),
                  ),
                ),
              const SizedBox(height: 16),
              _detail('Coordinates', '${r['lat']}, ${r['lng']}'),
              _detail('Submitted', recordTime(r['ts'])),
              _detail('Report ID', '${r['id']}'),
              _detail('Review', '${r['reviewStatus'] ?? 'pending'}'),
              _detail('Review note', '${r['reviewNote'] ?? 'No review note'}'),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

class AdminRoadsView extends StatefulWidget {
  const AdminRoadsView({
    super.key,
    required this.roads,
    required this.readOnly,
    required this.onEdit,
    required this.onAdd,
    required this.onMap,
  });
  final List<AdminRecord> roads;
  final bool readOnly;
  final void Function(AdminRecord, String) onEdit;
  final ValueChanged<String> onAdd;
  final VoidCallback onMap;
  @override
  State<AdminRoadsView> createState() => _AdminRoadsViewState();
}

class _AdminRoadsViewState extends State<AdminRoadsView> {
  String _search = '', _status = 'All conditions', _source = 'All locations';
  @override
  Widget build(BuildContext context) {
    final filtered =
        widget.roads
            .where(
              (r) =>
                  recordName(r).toLowerCase().contains(_search) &&
                  (_status == 'All conditions' ||
                      roadCondition(r) == _status) &&
                  (_source == 'All locations' ||
                      r['source'] ==
                          (_source == 'Sites' ? 'sites' : 'segments')),
            )
            .toList()
          ..sort((a, b) => recordName(a).compareTo(recordName(b)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminHeading(
          'Road overview',
          'Monitor classifications, maintain locations, and resolve reported hazards.',
          action: OutlinedButton.icon(
            onPressed: widget.onMap,
            icon: const Icon(Icons.map_outlined, size: 17),
            label: const Text('Open live map'),
          ),
        ),
        const SizedBox(height: 18),
        AdminMetricGrid(
          items: [
            (
              label: 'Monitored locations',
              value: '${widget.roads.length}',
              hint: 'Sites and road segments',
              icon: Icons.alt_route,
              color: adminBlue,
            ),
            (
              label: 'Reported passable',
              value:
                  '${widget.roads.where((r) => roadCondition(r) == 'Passable').length}',
              hint: 'Normal classifications',
              icon: Icons.check_circle_outline,
              color: adminTeal,
            ),
            (
              label: 'Use caution',
              value:
                  '${widget.roads.where((r) => roadCondition(r) == 'Caution').length}',
              hint: 'Warning classifications',
              icon: Icons.warning_amber,
              color: adminAmber,
            ),
            (
              label: 'Restricted',
              value:
                  '${widget.roads.where((r) => roadCondition(r) == 'Restricted').length}',
              hint: 'Critical or closed classifications',
              icon: Icons.block,
              color: adminRed,
            ),
          ],
        ),
        const SizedBox(height: 20),
        AdminSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminHeading(
                'Monitored road directory',
                'Unknown classifications are shown as Not reported. Set resolved hazards to Normal.',
                action: PopupMenuButton<String>(
                  enabled: !widget.readOnly,
                  onSelected: widget.onAdd,
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'sites',
                      child: Text('Add monitored site'),
                    ),
                    PopupMenuItem(
                      value: 'segments',
                      child: Text('Add road segment'),
                    ),
                  ],
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: widget.readOnly
                          ? const Color(0xFFE9EDF3)
                          : adminInk,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add,
                          size: 17,
                          color: widget.readOnly ? adminMuted : Colors.white,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Add location',
                          style: TextStyle(
                            fontFamily: 'Roboto',
                            color: widget.readOnly ? adminMuted : Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _Filters(
                searchLabel: 'Search road or site name',
                onSearch: (s) => setState(() => _search = s.toLowerCase()),
                filters: [
                  _dropdown('Condition', _status, [
                    'All conditions',
                    'Passable',
                    'Caution',
                    'Restricted',
                    'Not reported',
                  ], (s) => setState(() => _status = s)),
                  _dropdown('Location type', _source, [
                    'All locations',
                    'Sites',
                    'Road segments',
                  ], (s) => setState(() => _source = s)),
                ],
              ),
              const SizedBox(height: 18),
              if (filtered.isEmpty)
                const AdminEmpty(
                  'No monitored locations in this view',
                  'Add a site or road segment, or change your filters.',
                  icon: Icons.add_road,
                ),
              ...filtered.map(
                (r) => Container(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: Color(0xFFEBEFF5)),
                    ),
                  ),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final label = Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: conditionColor(
                                roadCondition(r),
                              ).withValues(alpha: .08),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              r['source'] == 'sites'
                                  ? Icons.location_on_outlined
                                  : Icons.add_road,
                              size: 21,
                              color: conditionColor(roadCondition(r)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  recordName(r),
                                  style: const TextStyle(
                                    fontFamily: 'Roboto',
                                    fontWeight: FontWeight.w600,
                                    color: adminInk,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  '${r['source'] == 'sites' ? 'Monitored site' : 'Road segment'} · ${_coordinate(r)}',
                                  style: const TextStyle(
                                    fontFamily: 'Roboto',
                                    fontSize: 11,
                                    color: adminMuted,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Updated ${recordTime(r['updatedAt'] ?? r['timestamp'])}',
                                  style: const TextStyle(
                                    fontFamily: 'Roboto',
                                    fontSize: 10,
                                    color: adminMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                      final actions = Wrap(
                        spacing: 12,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          AdminBadge(roadCondition(r)),
                          OutlinedButton.icon(
                            onPressed: widget.readOnly
                                ? null
                                : () => widget.onEdit(r, '${r['source']}'),
                            icon: const Icon(Icons.edit_outlined, size: 15),
                            label: const Text('Manage'),
                          ),
                        ],
                      );
                      if (box.maxWidth < 700) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            label,
                            const SizedBox(height: 12),
                            actions,
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: label),
                          const SizedBox(width: 16),
                          actions,
                        ],
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '${filtered.length} of ${widget.roads.length} monitored locations · Times shown in PHT',
                style: const TextStyle(
                  fontFamily: 'Roboto',
                  color: adminMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _coordinate(AdminRecord r) {
    final coords = r['coords'] is Map ? r['coords'] as Map : const {};
    final lat = double.tryParse(
          '${r['lat'] ?? r['latitude'] ?? coords['lat']}',
        ),
        lng = double.tryParse(
          '${r['lng'] ?? r['lon'] ?? r['longitude'] ?? coords['lng']}',
        );
    if (lat == null || lng == null || !lat.isFinite || !lng.isFinite) {
      return 'Coordinates not reported';
    }
    return '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';
  }
}

Widget _detail(String label, String value) => Padding(
  padding: const EdgeInsets.only(bottom: 14),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label.toUpperCase(),
        style: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: adminMuted,
          letterSpacing: .8,
        ),
      ),
      const SizedBox(height: 5),
      SelectableText(
        value,
        style: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 13,
          color: adminInk,
        ),
      ),
    ],
  ),
);

Widget _dropdown(
  String label,
  String value,
  List<String> values,
  ValueChanged<String> changed,
) => SizedBox(
  width: 175,
  child: DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(
      labelText: label,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    ),
    style: const TextStyle(fontFamily: 'Roboto', fontSize: 12, color: adminInk),
    items: values
        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
        .toList(),
    onChanged: (s) {
      if (s != null) changed(s);
    },
  ),
);

class _Filters extends StatelessWidget {
  const _Filters({
    required this.searchLabel,
    required this.onSearch,
    required this.filters,
  });
  final String searchLabel;
  final ValueChanged<String> onSearch;
  final List<Widget> filters;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final search = TextField(
        onChanged: onSearch,
        style: const TextStyle(fontFamily: 'Roboto', fontSize: 13),
        decoration: InputDecoration(
          hintText: searchLabel,
          prefixIcon: const Icon(Icons.search, size: 19),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 15,
          ),
        ),
      );
      if (box.maxWidth >= 780) {
        return Row(
          children: [
            Expanded(child: search),
            const SizedBox(width: 12),
            ...filters.expand((w) => [w, const SizedBox(width: 8)]),
          ],
        );
      }
      return Column(
        children: [
          search,
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(spacing: 10, runSpacing: 10, children: filters),
          ),
        ],
      );
    },
  );
}
