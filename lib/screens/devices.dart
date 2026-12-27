import '../data/weather_feed.dart';
// lib/screens/devices.dart
// Live device + sensor readouts (Realtime DB) with designed tiles & gauges.
//
// Reads:
//   - /devices/sensor-node-01/latest
//   - /latest_gps_data
//
// UI:
//   - Status chips (flood/rain) + "Road: <PASSABLE/...>" pill
//   - Sensor tiles for Temperature, Humidity, Wind (with tiny gauges)
//   - Device GPS card with coordinate chips & meta
//
// No extra packages required.

import 'package:flood_nav/widgets/responsive_app_shell.dart';
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/services.dart';

const kNavy = Color(0xFF0D1D50);

class DevicesPage extends StatelessWidget {
  static const routeName = '/devices';
  const DevicesPage({super.key});

  @override
  Widget build(BuildContext context) {
    // slightly smaller text to prevent overflow on compact phones
    return MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: const TextScaler.linear(0.92)),
      child: const ResponsiveAppShell(
        title: 'Devices & sensors',
        subtitle: 'Live environmental telemetry and GPS health',
        currentRoute: '/devices',
        maxContentWidth: 1180,
        body: LayoutBuilder(builder: _DevicesLayout.build),
      ),
    );
  }
}

abstract final class _DevicesLayout {
  static Widget build(BuildContext context, BoxConstraints constraints) {
    if (constraints.maxWidth >= 820) {
      return const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 6, child: _WeatherCard()),
          SizedBox(width: 18),
          Expanded(flex: 4, child: _GpsCard()),
        ],
      );
    }
    return const Column(
      children: [_WeatherCard(), SizedBox(height: 16), _GpsCard()],
    );
  }
}

/* -------------------- WEATHER CARD -------------------- */

class _WeatherCard extends StatelessWidget {
  const _WeatherCard();

  Stream<_Wx?> get _stream => FirebaseDatabase.instance
      .ref(StationPaths.latest)
      .onValue
      .map(
        (e) => e.snapshot.value is Map
            ? _Wx.fromMap(e.snapshot.value as Map)
            : null,
      );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<_Wx?>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const _CardShell(
            title: 'Weather (latest)',
            child: Center(
              child: SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }

        if (snap.hasError) {
          return const _CardShell(
            title: 'Weather (latest)',
            child: _EmptyRow(
              'Unable to read sensor data. Check database access.',
            ),
          );
        }
        final wx = snap.data;
        if (wx == null) {
          return const _CardShell(
            title: 'Weather (latest)',
            child: _EmptyRow('No weather data yet.'),
          );
        }

        final floodBadge = _StatusBadge.fromStatus(wx.floodStatus);
        final rainBadge = _StatusBadge.fromStatus(wx.rainStatus);

        return _CardShell(
          title: 'Weather (latest)',
          trailing: _StatusPill(
            label: 'Road: ${floodBadge.label}',
            color: floodBadge.color,
            icon: floodBadge.icon,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Chip(
                    text: wx.floodStatus.trim().isEmpty
                        ? 'Flood: not reported'
                        : wx.floodStatus,
                    color: floodBadge.color,
                  ),
                  _Chip(
                    text: wx.rainStatus.trim().isEmpty
                        ? 'Rain: not reported'
                        : wx.rainStatus,
                    color: rainBadge.color,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, c) {
                  // responsive: 3 tiles on wide, 2 tiles on compact
                  final perRow = c.maxWidth > 430 ? 3 : 2;
                  final gap = 10.0;
                  final tileW = (c.maxWidth - gap * (perRow - 1)) / perRow;
                  final tiles = <Widget>[
                    _SensorTile(
                      width: tileW,
                      icon: Icons.thermostat_auto_rounded,
                      label: 'Temperature',
                      value: wx.temperature != null
                          ? '${wx.temperature!.toStringAsFixed(1)} °C'
                          : '—',
                      gauge: wx.temperature == null
                          ? null
                          : _GaugeValue(wx.temperature!, min: -5, max: 45),
                      colors: const [Color(0xFFFFE7B8), Color(0xFFFFF3D6)],
                      accent: const Color(0xFFD97706),
                    ),
                    _SensorTile(
                      width: tileW,
                      icon: Icons.water_drop_rounded,
                      label: 'Humidity',
                      value: wx.humidity != null
                          ? '${wx.humidity!.toStringAsFixed(0)} %'
                          : '—',
                      gauge: wx.humidity == null
                          ? null
                          : _GaugeValue(wx.humidity!, min: 0, max: 100),
                      colors: const [Color(0xFFDDEBFF), Color(0xFFF0F6FF)],
                      accent: const Color(0xFF2563EB),
                    ),
                    _SensorTile(
                      width: tileW,
                      icon: Icons.air_rounded,
                      label: 'Wind',
                      value: wx.windSpeed != null
                          ? '${wx.windSpeed!.toStringAsFixed(1)} m/s'
                          : '—',
                      sub: wx.windDirection ?? '—',
                      gauge: wx.windSpeed == null
                          ? null
                          : _GaugeValue(wx.windSpeed!, min: 0, max: 20),
                      colors: const [Color(0xFFE8EAFD), Color(0xFFF2F3FF)],
                      accent: const Color(0xFF4338CA),
                    ),
                  ];

                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: tiles.take(perRow == 3 ? 3 : 2).toList()
                      ..addAll(
                        perRow == 2 && tiles.length == 3 ? [tiles[2]] : [],
                      ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.schedule, size: 16, color: Colors.black45),
                  const SizedBox(width: 6),
                  Text(
                    wx.prettyTime,
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/* -------------------- GPS CARD -------------------- */

class _GpsCard extends StatelessWidget {
  const _GpsCard();

  Stream<_Gps?> get _stream => FirebaseDatabase.instance
      .ref('latest_gps_data')
      .onValue
      .map(
        (e) => e.snapshot.value is Map
            ? _Gps.fromMap(e.snapshot.value as Map)
            : null,
      );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<_Gps?>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const _CardShell(
            title: 'Device GPS',
            child: Center(
              child: SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }

        final g = snap.data;
        if (g == null) {
          return const _CardShell(
            title: 'Device GPS',
            child: _EmptyRow('No device fix yet.'),
          );
        }

        return _CardShell(
          title: 'Device GPS',
          trailing: const Icon(
            Icons.radio_button_checked,
            color: Colors.blueAccent,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _CoordChip(
                    icon: Icons.my_location_rounded,
                    label: 'Latitude',
                    value: g.lat.toStringAsFixed(6),
                    onCopy: () => _copy(g.lat.toStringAsFixed(6)),
                  ),
                  _CoordChip(
                    icon: Icons.my_location_outlined,
                    label: 'Longitude',
                    value: g.lng.toStringAsFixed(6),
                    onCopy: () => _copy(g.lng.toStringAsFixed(6)),
                  ),
                  _MetaChip(
                    icon: Icons.height_rounded,
                    label: 'Altitude',
                    value: g.alt != null
                        ? '${g.alt!.toStringAsFixed(1)} m'
                        : '—',
                  ),
                  _MetaChip(
                    icon: Icons.satellite_alt_rounded,
                    label: 'Satellites',
                    value: g.sats?.toString() ?? '—',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.schedule, size: 16, color: Colors.black45),
                  const SizedBox(width: 6),
                  Text(
                    g.prettyTime,
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  static void _copy(String s) {
    Clipboard.setData(ClipboardData(text: s));
  }
}

/* -------------------- UI Building Blocks -------------------- */

class _CardShell extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;
  const _CardShell({required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            blurRadius: 12,
            color: Color(0x14000000),
            offset: Offset(0, 6),
          ),
        ],
        border: Border.all(color: const Color(0x11000000)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
              const Spacer(),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _SensorTile extends StatelessWidget {
  final double width;
  final IconData icon;
  final String label;
  final String value;
  final String? sub;
  final _GaugeValue? gauge; // optional tiny horizontal gauge
  final List<Color> colors;
  final Color accent;

  const _SensorTile({
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
    this.sub,
    this.gauge,
    required this.colors,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x11000000)),
        boxShadow: const [
          BoxShadow(
            blurRadius: 10,
            color: Color(0x11000000),
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: accent.withOpacity(.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 16, color: accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Colors.black.withOpacity(.95),
            ),
          ),
          if (sub != null)
            Text(
              sub!,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          if (gauge != null) ...[
            const SizedBox(height: 8),
            _MiniGauge(
              value: gauge!.value,
              min: gauge!.min,
              max: gauge!.max,
              color: accent,
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniGauge extends StatelessWidget {
  final double value, min, max;
  final Color color;
  const _MiniGauge({
    required this.value,
    required this.min,
    required this.max,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final pct = ((value - min) / (max - min)).clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 6,
        child: Stack(
          children: [
            Container(color: const Color(0x11000000)),
            FractionallySizedBox(
              widthFactor: pct,
              child: Container(color: color.withOpacity(.75)),
            ),
          ],
        ),
      ),
    );
  }
}

class _GaugeValue {
  final double value, min, max;
  const _GaugeValue(this.value, {required this.min, required this.max});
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
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 11,
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData icon;
  const _StatusPill({
    required this.label,
    required this.color,
    required this.icon,
  });
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _CoordChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onCopy;
  const _CoordChip({
    required this.icon,
    required this.label,
    required this.value,
    required this.onCopy,
  });
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F7FB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x11000000)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: kNavy),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Colors.black54),
          ),
          const SizedBox(width: 8),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(width: 6),
          InkWell(
            onTap: onCopy,
            child: const Icon(
              Icons.copy_rounded,
              size: 16,
              color: Colors.black45,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _MetaChip({
    required this.icon,
    required this.label,
    required this.value,
  });
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFDF5F5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x11000000)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Colors.deepOrange),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Colors.black54),
          ),
          const SizedBox(width: 8),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _EmptyRow extends StatelessWidget {
  final String text;
  const _EmptyRow(this.text);
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.info_outline, color: Colors.black45),
        const SizedBox(width: 8),
        Expanded(child: Text(text)),
      ],
    );
  }
}

/* -------------------- MODELS -------------------- */

class _Wx {
  final String floodStatus, rainStatus;
  final double? temperature, humidity, windSpeed;
  final String? windDirection;
  final DateTime? timestamp;

  _Wx({
    required this.floodStatus,
    required this.rainStatus,
    required this.temperature,
    required this.humidity,
    required this.windSpeed,
    required this.windDirection,
    required this.timestamp,
  });

  String get prettyTime {
    final t = timestamp;
    if (t == null) return '—';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)}  '
        '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  static _Wx fromMap(Map data) {
    final reading = WeatherReading.fromMap(Map<Object?, Object?>.from(data));
    return _Wx(
      floodStatus: reading.floodStatus,
      rainStatus: reading.rainStatus,
      temperature: reading.temperature,
      humidity: reading.humidity,
      windSpeed: reading.windSpeed,
      windDirection: reading.windDirection,
      timestamp: reading.timestamp?.add(const Duration(hours: 8)),
    );
  }
}

class _Gps {
  final double lat, lng;
  final double? alt;
  final int? sats;
  final DateTime? ts;

  _Gps({required this.lat, required this.lng, this.alt, this.sats, this.ts});

  String get prettyTime {
    final t = ts;
    if (t == null) return '—';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)}  '
        '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  static _Gps fromMap(Map data) {
    double toD(dynamic v) =>
        v is num ? v.toDouble() : double.tryParse('$v') ?? 0.0;

    // your RTDB uses "timestamp" as a string like "2025-10-23 17:24:06"
    final rawTs = data['timestamp'] ?? data['Timestamp'];
    DateTime? ts;
    if (rawTs is int) {
      ts = DateTime.fromMillisecondsSinceEpoch(rawTs);
    } else if (rawTs is String) {
      final norm = rawTs.contains('T') ? rawTs : rawTs.replaceFirst(' ', 'T');
      ts = DateTime.tryParse(norm);
    }

    return _Gps(
      // map latitude/longitude instead of lat/lng
      lat: toD(data['latitude'] ?? data['lat']),
      lng: toD(data['longitude'] ?? data['lng']),
      // map altitude instead of alt_m
      alt: data['altitude'] != null
          ? toD(data['altitude'])
          : (data['alt_m'] != null ? toD(data['alt_m']) : null),
      sats: data['satellites'] is int
          ? data['satellites'] as int
          : int.tryParse('${data['satellites']}'),
      ts: ts,
    );
  }
}

/* -------------------- STATUS BADGE MODEL -------------------- */

class _StatusBadge {
  final String label;
  final Color color;
  final IconData icon;

  const _StatusBadge({
    required this.label,
    required this.color,
    required this.icon,
  });

  factory _StatusBadge.fromStatus(String raw) {
    final u = raw.toUpperCase();
    if (u.contains('CRITICAL') ||
        u.contains('DANGER') ||
        u.contains('RED') ||
        u.contains('NOT PASSABLE')) {
      return const _StatusBadge(
        label: 'NOT PASSABLE',
        color: Colors.red,
        icon: Icons.block,
      );
    }
    if (u.contains('ALERT') ||
        u.contains('WATCH') ||
        u.contains('ORANGE') ||
        u.contains('YELLOW') ||
        u.contains('CAUTION')) {
      return const _StatusBadge(
        label: 'USE CAUTION',
        color: Colors.orange,
        icon: Icons.warning_amber_rounded,
      );
    }
    if ([
      'NO FLOOD',
      'SAFE',
      'NORMAL',
      'GREEN',
      'OPEN',
      'PASSABLE',
    ].contains(u.trim())) {
      return const _StatusBadge(
        label: 'PASSABLE',
        color: Colors.green,
        icon: Icons.check_circle_outline,
      );
    }
    return const _StatusBadge(
      label: 'UNKNOWN',
      color: Colors.blueGrey,
      icon: Icons.help_outline,
    );
  }
}
