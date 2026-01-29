// lib/screens/home-screen.dart — FloodNav dashboard (responsive + realtime)

import 'package:flood_nav/widgets/drawer-side.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

const kNavy = Color(0xFF0D1D50);
const kBg = Color(0xFFF7F9FC);

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _db = FirebaseDatabase.instance;

  // ---- LIVE COUNTS (segments) ----
  Stream<Map<String, int>> get _segmentCountsStream {
    final ref = _db.ref('segments');
    return ref.onValue.map((event) {
      final counts = <String, int>{
        'TOTAL': 0,
        'OPEN': 0,
        'YELLOW': 0,
        'ORANGE': 0,
        'RED': 0
      };
      final v = event.snapshot.value;
      if (v is Map) {
        for (final e in v.entries) {
          final m = e.value as Map? ?? {};
          final status = (m['status'] ?? 'OPEN').toString().toUpperCase();
          counts['TOTAL'] = (counts['TOTAL'] ?? 0) + 1;
          if (counts.containsKey(status)) {
            counts[status] = (counts[status] ?? 0) + 1;
          }
        }
      }
      return counts;
    });
  }

  // ---- WEATHER NOW ----
  Stream<_WeatherNow?> get _weatherStream =>
      _db.ref('latest_weather_data').onValue.map((e) {
        final v = e.snapshot.value;
        return (v is Map) ? _WeatherNow.fromMap(v) : null;
      });

  // ---- RECENT REPORTS (used in "Recent Alerts") ----
  Stream<List<_ReportItem>> get _recentReportsStream =>
      _db.ref('reports').onValue.map((event) {
        final v = event.snapshot.value;
        final out = <_ReportItem>[];

        if (v is Map) {
          for (final entry in v.entries) {
            final val = entry.value;
            if (val is Map) {
              out.add(_ReportItem.fromMap(
                id: entry.key.toString(),
                data: val,
              ));
            }
          }
        }
        out.sort((a, b) => b.ts.compareTo(a.ts));
        return out.take(5).toList();
      });

  // ---- USER REPORTS (last 24h) ----
  Stream<int> get _reportCount24hStream {
    final cutoffMs =
        DateTime.now().millisecondsSinceEpoch - 24 * 60 * 60 * 1000;
    final ref =
    _db.ref('reports').orderByChild('ts').startAt(cutoffMs.toDouble());

    return ref.onValue.map((event) {
      final v = event.snapshot.value;
      if (v is Map) return v.length;
      return 0;
    });
  }

  Future<void> _signOut() => FirebaseAuth.instance.signOut();

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final name = (user?.displayName?.trim().isNotEmpty ?? false)
        ? user!.displayName!.trim()
        : 'there';

    final w = MediaQuery.of(context).size.width;
    // font scale: a tad smaller on compact widths
    final textScale = w < 420 ? 0.93 : (w < 800 ? 0.98 : 1.0);

    // grid columns by width
    int _colsFor(double width) {
      if (width >= 1200) return 4;
      if (width >= 900) return 3;
      if (width >= 600) return 2;
      return 2;
    }

    return MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        backgroundColor: kBg,
        appBar: AppBar(
          title: const Text('FloodNav', style: TextStyle(color: Colors.white)),
          backgroundColor: kNavy,
          iconTheme: const IconThemeData(color: Colors.white),
          actions: [
            // IconButton(onPressed: _signOut, icon: const Icon(Icons.logout))
          ],
        ),
        drawer: FloodNavDrawer(),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, c) {
              final cols = _colsFor(c.maxWidth);
              final cardHeight = c.maxWidth >= 900 ? 134.0 : 118.0;

              return ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  _HeroHeader(name: name),

                  // WEATHER + road status (live)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: StreamBuilder<_WeatherNow?>(
                      stream: _weatherStream,
                      builder: (context, snap) {
                        return _WeatherNowCard(
                          weather: snap.data,
                          loading:
                          snap.connectionState == ConnectionState.waiting,
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 8),

                  // ROAD-FLOOD STATUS CARDS (responsive grid)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: StreamBuilder<Map<String, int>>(
                      stream: _segmentCountsStream,
                      builder: (context, snap) {
                        final counts = snap.data ??
                            const {
                              'TOTAL': 0,
                              'OPEN': 0,
                              'YELLOW': 0,
                              'ORANGE': 0,
                              'RED': 0
                            };

                        return GridView(
                          padding: EdgeInsets.zero,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                          SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: cols,
                            mainAxisExtent: cardHeight,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                          ),
                          children: [
                            _StatCard(
                              title: 'Safe segments',
                              subtitle: 'Roads currently PASSABLE',
                              value: '${counts['OPEN'] ?? 0}',
                              color: Colors.green,
                            ),
                            _StatCard(
                              title: 'At-risk segments',
                              subtitle: 'WATCH / CAUTION (YELLOW / ORANGE)',
                              value:
                              '${(counts['ORANGE'] ?? 0) + (counts['YELLOW'] ?? 0)}',
                              color: Colors.amber,
                            ),
                            _StatCard(
                              title: 'Flooded / closed',
                              subtitle: 'Marked NOT PASSABLE (RED)',
                              value: '${counts['RED'] ?? 0}',
                              color: Colors.red,
                            ),
                            _StatCard(
                              title: 'Community reports (24h)',
                              subtitle: 'Reports from residents in 24 hours',
                              valueStream: _reportCount24hStream,
                              color: Colors.indigo,
                            ),
                          ],
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 16),

                  // RECENT REPORTS shown as "Recent Alerts"
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Recent Alerts',
                            style: Theme.of(context).textTheme.titleLarge),
                        TextButton(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Full reports view coming soon.'),
                              ),
                            );
                          },
                          child: const Text('View all'),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: StreamBuilder<List<_ReportItem>>(
                      stream: _recentReportsStream,
                      builder: (context, snap) {
                        if (snap.connectionState == ConnectionState.waiting) {
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        final items = snap.data ?? const [];
                        if (items.isEmpty) {
                          return const _EmptyCard(
                            message: "No reports yet. You're clear for now.",
                          );
                        }
                        return Column(
                          children:
                          items.map((a) => _ReportTile(item: a)).toList(),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/* ----------------- UI widgets ----------------- */

class _HeroHeader extends StatelessWidget {
  final String name;
  const _HeroHeader({required this.name});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0D1D50), Color(0xFF1743A7)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
              blurRadius: 18,
              color: Color(0x33000000),
              offset: Offset(0, 8))
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.water_drop, color: Colors.white, size: 56),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Hey, $name 👋',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                const Text(
                  'Live road-watch, flood alerts, and safe routes—right when you need them.',
                  style: TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WeatherNowCard extends StatelessWidget {
  final _WeatherNow? weather;
  final bool loading;
  const _WeatherNowCard({required this.weather, this.loading = false});

  Color _badgeColor(String status) {
    switch (status.toUpperCase()) {
      case 'DANGER':
      case 'RED':
        return Colors.red;
      case 'HEAVY RAIN':
      case 'ORANGE':
      case 'ALERT':
        return Colors.orange;
      case 'WATCH':
      case 'YELLOW':
        return Colors.amber;
      default:
        return Colors.green;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
              blurRadius: 10, color: Color(0x14000000), offset: Offset(0, 6))
        ],
      ),
      child: loading
          ? const Center(
          child: SizedBox(
              height: 24,
              width: 24,
              child: CircularProgressIndicator()))
          : (weather == null)
          ? const _EmptyRow(message: 'No weather data yet.')
          : Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.cloud_outlined, color: kNavy),
              const SizedBox(width: 8),
              Text('Weather now',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const Spacer(),
              _Chip(
                  text: weather!.floodStatus,
                  color: _badgeColor(weather!.floodStatus)),
              const SizedBox(width: 8),
              _Chip(
                  text: weather!.rainStatus,
                  color: _badgeColor(weather!.rainStatus)),
            ],
          ),
          const SizedBox(height: 12),

          // Road status banner (from floodStatus only)
          _RoadStatusBanner(weather: weather!),
          const SizedBox(height: 8),

          Row(
            children: [
              _KpiBig(
                label: 'Temp',
                value: weather!.temperature != null
                    ? '${weather!.temperature!.toStringAsFixed(1)} °C'
                    : '—',
              ),
              _KpiBig(
                label: 'Humidity',
                value: weather!.humidity != null
                    ? '${weather!.humidity!.toStringAsFixed(0)} %'
                    : '—',
              ),
              _KpiBig(
                label: 'Wind',
                value: weather!.windSpeed != null
                    ? '${weather!.windSpeed!.toStringAsFixed(1)} m/s'
                    : '—',
                sub: weather!.windDirection ?? '—',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            weather!.timestamp != null
                ? 'Updated ${weather!.prettyTime}'
                : 'Updated: —',
            style: const TextStyle(
                fontSize: 12, color: Colors.black54),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;
  final Color color;
  const _Chip({required this.text, required this.color});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color),
      ),
      child: Text(text,
          style: TextStyle(
              color: color, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }
}

class _KpiBig extends StatelessWidget {
  final String label;
  final String value;
  final String? sub;
  const _KpiBig({required this.label, required this.value, this.sub});
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 12, color: Colors.black54)),
          const SizedBox(height: 2),
          Text(value,
              style:
              const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          if (sub != null)
            Text(sub!,
                style: const TextStyle(fontSize: 12, color: Colors.black54)),
        ],
      ),
    );
  }
}

class _EmptyRow extends StatelessWidget {
  final String message;
  const _EmptyRow({required this.message});
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.info_outline, color: Colors.black45),
        const SizedBox(width: 8),
        Expanded(child: Text(message)),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String? value;
  final Stream<int>? valueStream;
  final Color color;

  const _StatCard({
    required this.title,
    required this.subtitle,
    this.value,
    this.valueStream,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    const valueStyle =
    TextStyle(fontSize: 22, fontWeight: FontWeight.w800);

    Widget valueWidget;
    if (valueStream != null) {
      valueWidget = StreamBuilder<int>(
        stream: valueStream,
        builder: (context, snap) {
          final v = snap.data?.toString() ??
              (snap.connectionState == ConnectionState.waiting ? '…' : '0');
          return Text(v, style: valueStyle);
        },
      );
    } else {
      valueWidget = Text(value ?? '-', style: valueStyle);
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
              blurRadius: 10,
              color: Color(0x14000000),
              offset: Offset(0, 6))
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 8,
            height: 44,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.black54,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          valueWidget,
        ],
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  final String message;
  const _EmptyCard({required this.message});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x11000000)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: Colors.black45),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}

class _RoadStatusBanner extends StatelessWidget {
  final _WeatherNow weather;
  const _RoadStatusBanner({required this.weather});

  @override
  Widget build(BuildContext context) {
    final fs = weather.floodStatus.toUpperCase();
    String text, reason;
    Color color;

    if (fs.contains('DANGER') ||
        fs.contains('RED') ||
        fs.contains('CLOSED') ||
        fs.contains('NOT PASSABLE')) {
      text = 'NOT PASSABLE';
      color = Colors.red;
    } else if (fs.contains('ALERT') ||
        fs.contains('ORANGE') ||
        fs.contains('WATCH') ||
        fs.contains('YELLOW') ||
        fs.contains('CAUTION')) {
      text = 'USE CAUTION';
      color = Colors.orange;
    } else if (fs.contains('SAFE') ||
        fs.contains('OPEN') ||
        fs.contains('GREEN') ||
        fs.contains('NORMAL')) {
      text = 'PASSABLE';
      color = Colors.green;
    } else {
      text = 'USE CAUTION';
      color = Colors.orange;
    }
    reason = 'Flood status: ${weather.floodStatus}';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(.10),
        border: Border.all(color: color.withOpacity(.6)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            text == 'PASSABLE'
                ? Icons.check_circle_outline
                : text == 'USE CAUTION'
                ? Icons.warning_amber_rounded
                : Icons.block,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text,
                    style: TextStyle(
                        color: color,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)),
                Text(reason,
                    style: const TextStyle(
                        fontSize: 12, color: Colors.black54)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/* ----------------- models ----------------- */

class _WeatherNow {
  final String floodStatus;
  final String rainStatus;
  final double? temperature;
  final double? humidity;
  final double? windSpeed;
  final String? windDirection;
  final DateTime? timestamp;

  String get prettyTime => timestamp == null
      ? '—'
      : '${timestamp!.year}-${timestamp!.month.toString().padLeft(2, '0')}-${timestamp!.day.toString().padLeft(2, '0')}  '
      '${timestamp!.hour.toString().padLeft(2, '0')}:${timestamp!.minute.toString().padLeft(2, '0')}:${timestamp!.second.toString().padLeft(2, '0')}';

  _WeatherNow({
    required this.floodStatus,
    required this.rainStatus,
    required this.temperature,
    required this.humidity,
    required this.timestamp,
    required this.windDirection,
    required this.windSpeed,
  });

  static _WeatherNow fromMap(Map data) {
    DateTime? ts;
    final rawTs = data['timestamp'];
    if (rawTs is int) {
      ts = DateTime.fromMillisecondsSinceEpoch(rawTs);
    } else if (rawTs is String) {
      final norm =
      rawTs.contains('T') ? rawTs : rawTs.replaceFirst(' ', 'T');
      ts = DateTime.tryParse(norm);
    }

    double? toD(dynamic v) {
      if (v == null) return null;
      if (v is num) return v.toDouble();
      return double.tryParse(v.toString());
    }

    return _WeatherNow(
      floodStatus: (data['floodStatus'] ?? 'SAFE').toString(),
      rainStatus: (data['rainStatus'] ?? '—').toString(),
      temperature: toD(data['temperature']),
      humidity: toD(data['humidity']),
      timestamp: ts,
      windDirection: data['windDirection']?.toString(),
      windSpeed: toD(data['windSpeed']),
    );
  }
}

/* ----------------- reports for Recent Alerts ----------------- */

class _ReportItem {
  final String id;
  final String status; // PASSABLE / CAUTION / NOT PASSABLE-ish
  final String note;
  final String road;
  final DateTime ts;

  _ReportItem({
    required this.id,
    required this.status,
    required this.note,
    required this.road,
    required this.ts,
  });

  static DateTime _toTs(dynamic v) {
    if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
    if (v is String) {
      final t = int.tryParse(v);
      if (t != null) return DateTime.fromMillisecondsSinceEpoch(t);
      final iso = v.contains('T') ? v : v.replaceFirst(' ', 'T');
      return DateTime.tryParse(iso) ?? DateTime.now();
    }
    return DateTime.now();
  }

  factory _ReportItem.fromMap({required String id, required Map data}) {
    return _ReportItem(
      id: id,
      status: (data['status'] ?? '').toString(),
      note: (data['note'] ?? '').toString(),
      road: (data['road'] ?? '').toString(),
      ts: _toTs(data['ts']),
    );
  }
}

class _ReportTile extends StatelessWidget {
  final _ReportItem item;
  const _ReportTile({required this.item});

  Color _statusColor(String s) {
    final up = s.toUpperCase();
    if (up.contains('NOT') || up.contains('RED') || up.contains('DANGER')) {
      return Colors.red;
    }
    if (up.contains('CAUTION') ||
        up.contains('YELLOW') ||
        up.contains('ORANGE')) {
      return Colors.orange;
    }
    return Colors.green;
  }

  String _statusText(String s) {
    final up = s.toUpperCase();
    if (up.contains('NOT') || up.contains('RED') || up.contains('DANGER')) {
      return 'NOT PASSABLE';
    }
    if (up.contains('CAUTION') ||
        up.contains('YELLOW') ||
        up.contains('ORANGE')) {
      return 'USE CAUTION';
    }
    return 'PASSABLE';
  }

  String _fmt(DateTime ts) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${ts.year}-${two(ts.month)}-${two(ts.day)} ${two(ts.hour)}:${two(ts.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = _statusColor(item.status);
    final statusLabel = _statusText(item.status);
    final roadLabel = item.road.isEmpty ? 'Unnamed road' : item.road;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.withOpacity(.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 8,
            height: 52,
            decoration:
            BoxDecoration(color: c, borderRadius: BorderRadius.circular(8)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _MiniBadge(
                        text: statusLabel,
                        color: c.withOpacity(.12),
                        fg: c),
                    const Spacer(),
                    Text(
                      _fmt(item.ts),
                      style: const TextStyle(
                          fontSize: 11, color: Colors.black54),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  roadLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (item.note.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    item.note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12, color: Colors.black87),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  final String text;
  final Color color;
  final Color fg;
  const _MiniBadge(
      {required this.text, required this.color, required this.fg});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding:
      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(text,
          style: TextStyle(
              color: fg, fontWeight: FontWeight.w700, fontSize: 10)),
    );
  }
}
