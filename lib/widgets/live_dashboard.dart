import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../data/weather_feed.dart';

const _ink = Color(0xFF102645);
const _muted = Color(0xFF63758A);
const _blue = Color(0xFF2268DF);
const _teal = Color(0xFF008A86);
const _amber = Color(0xFFA86509);

String readingTime(DateTime? time, {bool short = false}) => time == null
    ? 'Timestamp unavailable'
    : DateFormat(
        short ? 'HH:mm:ss' : 'MMM d, yyyy · HH:mm:ss',
      ).format(time.toUtc().add(const Duration(hours: 8)));

String _value(double? value, [int decimals = 1]) =>
    value == null ? '—' : value.toStringAsFixed(decimals);

class LiveDashboard extends StatefulWidget {
  const LiveDashboard({
    super.key,
    required this.now,
    required this.latest,
    required this.history,
    required this.connected,
    this.loading = false,
    this.historyLoading = false,
    this.error,
    this.historyError,
    this.firstName = 'there',
    this.onMap,
    this.onReport,
    this.onDevices,
  });

  final DateTime now;
  final WeatherReading? latest;
  final List<WeatherReading> history;
  final bool connected, loading, historyLoading;
  final String? error, historyError;
  final String firstName;
  final VoidCallback? onMap, onReport, onDevices;

  @override
  State<LiveDashboard> createState() => _LiveDashboardState();
}

class _LiveDashboardState extends State<LiveDashboard> {
  int _metric = 0;
  final _labels = const ['Temperature', 'Humidity', 'Wind speed'];
  final _units = const ['°C', '%', 'm/s'];

  double? _measure(WeatherReading reading) => switch (_metric) {
    0 => reading.temperature,
    1 => reading.humidity,
    _ => reading.windSpeed,
  };

  @override
  Widget build(BuildContext context) {
    final latest = widget.latest;
    final fresh = latest?.isFresh(widget.now) ?? false;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 12,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'YOUR COMMUNITY, IN VIEW',
                      style: TextStyle(
                        color: _teal,
                        fontSize: 11,
                        letterSpacing: 1.8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Good day, ${widget.firstName}.',
                      style: TextStyle(
                        color: _ink,
                        fontSize: wide ? 30 : 25,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'A clearer picture of conditions around you.',
                      style: TextStyle(color: _muted, fontSize: 14),
                    ),
                  ],
                ),
                StatusBadge(
                  text: widget.connected
                      ? 'Database connected'
                      : 'Database disconnected',
                  color: widget.connected ? _teal : _muted,
                  icon: widget.connected
                      ? Icons.wifi_rounded
                      : Icons.wifi_off_rounded,
                ),
              ],
            ),
            const SizedBox(height: 24),
            _overview(latest, fresh, wide),
            const SizedBox(height: 20),
            if (widget.error != null) ...[
              _Notice(text: widget.error!, icon: Icons.cloud_off_rounded),
              const SizedBox(height: 16),
            ],
            if (widget.loading) ...[
              const LinearProgressIndicator(minHeight: 3),
              const SizedBox(height: 12),
            ],
            _metrics(latest, constraints.maxWidth),
            const SizedBox(height: 24),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 7, child: _trends()),
                  const SizedBox(width: 20),
                  Expanded(flex: 4, child: _station(latest, fresh)),
                ],
              )
            else ...[
              _trends(),
              const SizedBox(height: 20),
              _station(latest, fresh),
            ],
            const SizedBox(height: 24),
            _recent(constraints.maxWidth),
            const SizedBox(height: 20),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              children: [
                const Text(
                  'AGOOWATCH  /  Community monitoring',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _muted,
                  ),
                ),
                const Text(
                  'Times shown in Philippine Standard Time (UTC+8)',
                  style: TextStyle(fontSize: 11, color: _muted),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _overview(WeatherReading? reading, bool fresh, bool wide) {
    final available = reading != null;
    final known = reading?.floodStatus.isNotEmpty ?? false;
    final headline = widget.loading
        ? 'Connecting to your station'
        : !available
        ? 'Waiting for the first reading'
        : !fresh
        ? 'Your station needs a fresh update'
        : !known
        ? 'Connected. Flood status not reported.'
        : 'The latest conditions, at a glance';
    final description = !available
        ? 'Sensor readings will appear here automatically when the station sends data.'
        : !fresh
        ? 'The last record is more than 5 minutes old, or its time cannot be verified. These readings do not confirm current road conditions.'
        : 'New readings appear automatically. Check the reported status before planning your journey.';
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            StatusBadge(
              text: fresh && widget.connected && widget.error == null
                  ? 'Recent sensor reading'
                  : 'Latest recorded conditions',
              color: const Color(0xFFB6EDE1),
              dark: true,
              icon: Icons.sensors_rounded,
            ),
            if (available && !fresh)
              const StatusBadge(
                text: 'Update overdue',
                color: Color(0xFFFFDB98),
                dark: true,
                icon: Icons.schedule_rounded,
              ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          headline,
          style: TextStyle(
            color: Colors.white,
            fontSize: wide ? 28 : 23,
            height: 1.2,
            letterSpacing: -.6,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          description,
          style: const TextStyle(
            color: Color(0xFFC4D7E6),
            fontSize: 14,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 22),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            SizedBox(
              width: wide ? null : double.infinity,
              child: FilledButton.icon(
                onPressed: widget.onMap,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFBFF5EF),
                  foregroundColor: const Color(0xFF083B49),
                  minimumSize: const Size(48, 50),
                  textStyle: const TextStyle(
                    fontFamily: 'Roboto',
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: const Icon(Icons.map_outlined, size: 18),
                label: const Text('Open live map'),
              ),
            ),
            SizedBox(
              width: wide ? null : double.infinity,
              child: OutlinedButton.icon(
                onPressed: widget.onReport,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white.withValues(alpha: .05),
                  minimumSize: const Size(48, 50),
                  side: BorderSide(color: Colors.white.withValues(alpha: .3)),
                ),
                icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                label: const Text('Report a condition'),
              ),
            ),
          ],
        ),
      ],
    );
    final status = Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xE632637F), Color(0xD51D526E), Color(0xE21B6B77)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: .24)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2000102B),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFB2F5EB), Color(0xFF5CC9D6)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(color: Color(0x254FFFE2), blurRadius: 20),
                  ],
                ),
                child: const Icon(
                  Icons.water_rounded,
                  color: Color(0xFF0A465D),
                  size: 26,
                ),
              ),
              const Spacer(),
              const Icon(
                Icons.sensors_rounded,
                color: Color(0xFFABD9E2),
                size: 22,
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'REPORTED FLOOD STATUS',
            style: TextStyle(
              color: Color(0xFFBBD6DC),
              fontSize: 10,
              letterSpacing: 1.3,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            known ? reading!.floodStatus : 'Not reported',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 25,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            known
                ? 'Sensor status · ${fresh ? 'recent record' : 'older record'}'
                : 'The station has not supplied a flood classification.',
            style: const TextStyle(
              color: Color(0xFFC4D7E6),
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(color: Color(0xFF45677D), height: 1),
          ),
          Text(
            readingTime(reading?.timestamp),
            style: const TextStyle(color: Color(0xFFD6E5EF), fontSize: 12),
          ),
          const SizedBox(height: 4),
          const Text(
            'Last sensor timestamp · PHT',
            style: TextStyle(color: Color(0xFF9FBFCF), fontSize: 10),
          ),
        ],
      ),
    );
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFF335B85)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x25123155),
            blurRadius: 26,
            offset: Offset(0, 12),
          ),
        ],
        gradient: const LinearGradient(
          colors: [Color(0xFF102345), Color(0xFF174574), Color(0xFF116575)],
          stops: [0, .5, 1],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: const _OverviewBackdrop(),
        child: Padding(
          padding: EdgeInsets.all(wide ? 30 : 22),
          child: wide
              ? Row(
                  children: [
                    Expanded(flex: 7, child: info),
                    const SizedBox(width: 40),
                    Expanded(flex: 4, child: status),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [info, const SizedBox(height: 24), status],
                ),
        ),
      ),
    );
  }

  Widget _metrics(WeatherReading? reading, double width) {
    final columns = width >= 1000
        ? 4
        : width < 320
        ? 1
        : 2;
    final cardWidth = (width - (columns - 1) * 14) / columns;
    final cards = [
      _Metric(
        label: 'Temperature',
        value: _value(reading?.temperature),
        unit: '°C',
        icon: Icons.thermostat_rounded,
        color: _blue,
        caption: 'Station temperature',
      ),
      _Metric(
        label: 'Humidity',
        value: _value(reading?.humidity, 0),
        unit: '%',
        icon: Icons.water_drop_outlined,
        color: _teal,
        caption: 'Relative humidity',
      ),
      _Metric(
        label: 'Wind speed',
        value: _value(reading?.windSpeed),
        unit: 'm/s',
        icon: Icons.air_rounded,
        color: const Color(0xFF7860C4),
        caption: reading?.windDirection.isNotEmpty == true
            ? reading!.windDirection
            : 'Direction not reported',
      ),
      _Metric(
        label: 'Rain status',
        value: reading?.rainStatus.isNotEmpty == true
            ? reading!.rainStatus
            : 'Not reported',
        unit: '',
        icon: Icons.grain_rounded,
        color: _amber,
        caption: 'As reported by station',
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 14,
          runSpacing: 14,
          children: cards
              .map((card) => SizedBox(width: cardWidth, child: card))
              .toList(),
        ),
        const SizedBox(height: 10),
        const Text(
          'Readings are shown as stored. A zero is a recorded value; — means no value was received.',
          style: TextStyle(color: _muted, fontSize: 11, height: 1.5),
        ),
      ],
    );
  }

  Widget _trends() {
    final samples = widget.history;
    final values = samples.map(_measure).whereType<double>().toList();
    final min = values.isEmpty ? null : values.reduce(math.min);
    final max = values.isEmpty ? null : values.reduce(math.max);
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Heading(
            'Weather trends',
            'A closer look at the latest 60 stored samples',
            Icons.show_chart_rounded,
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(
              3,
              (index) => ChoiceChip(
                label: Text(
                  _labels[index],
                  style: const TextStyle(fontSize: 12),
                ),
                selected: _metric == index,
                showCheckmark: false,
                selectedColor: const Color(0xFFE3EDFF),
                onSelected: (_) => setState(() => _metric = index),
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (widget.historyLoading)
            const SizedBox(
              height: 180,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (widget.historyError != null)
            _Notice(text: widget.historyError!, icon: Icons.cloud_off_outlined)
          else if (values.isEmpty)
            const SizedBox(
              height: 180,
              child: Center(
                child: Text(
                  'No readings to chart yet.',
                  style: TextStyle(color: _muted),
                ),
              ),
            )
          else ...[
            Wrap(
              spacing: 24,
              runSpacing: 12,
              children: [
                _Number(
                  'Latest available',
                  '${_value(values.last)} ${_units[_metric]}',
                ),
                _Number('Low', '${_value(min)} ${_units[_metric]}'),
                _Number('High', '${_value(max)} ${_units[_metric]}'),
              ],
            ),
            const SizedBox(height: 22),
            Semantics(
              label:
                  '${_labels[_metric]} history: ${values.length} readings, minimum $min, maximum $max ${_units[_metric]}',
              child: SizedBox(
                height: 172,
                width: double.infinity,
                child: CustomPaint(
                  painter: _TrendPainter(
                    samples: samples,
                    measure: _measure,
                    metric: _metric,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  readingTime(samples.first.timestamp, short: true),
                  style: const TextStyle(fontSize: 10, color: _muted),
                ),
                Text(
                  readingTime(samples.last.timestamp, short: true),
                  style: const TextStyle(fontSize: 10, color: _muted),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          const Divider(height: 1),
          const SizedBox(height: 14),
          Text(
            '${samples.length} timestamped samples · Updates when new records arrive',
            style: const TextStyle(fontSize: 11, color: _muted, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _station(WeatherReading? reading, bool fresh) => _Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Heading(
          'Station health',
          'Connection and data freshness',
          Icons.sensors_rounded,
        ),
        const SizedBox(height: 22),
        _Detail(
          'Database link',
          widget.connected ? 'Connected' : 'Disconnected',
          color: widget.connected ? _teal : _muted,
        ),
        _Detail(
          'Sensor update',
          widget.loading
              ? 'Loading'
              : fresh
              ? 'Within 5 minutes'
              : 'Not recent',
          color: fresh ? _teal : _amber,
        ),
        _Detail(
          'Flood status',
          reading?.floodStatus.isNotEmpty == true
              ? reading!.floodStatus
              : 'Not reported',
        ),
        _Detail(
          'Wind direction',
          reading?.windDirection.isNotEmpty == true
              ? reading!.windDirection
              : 'Not reported',
        ),
        const SizedBox(height: 12),
        _Notice(
          text: widget.connected
              ? 'A database connection does not mean the sensor is sending fresh readings. Check the last update time.'
              : 'The live connection is unavailable. Any displayed readings are the last received values.',
          icon: Icons.info_outline_rounded,
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: widget.onDevices,
            icon: const Icon(Icons.developer_board_outlined, size: 18),
            label: const Text('View devices'),
          ),
        ),
      ],
    ),
  );

  Widget _recent(double width) {
    final samples = widget.history.reversed.take(6).toList();
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Heading(
            'Recent observations',
            'Actual station records, newest first',
            Icons.history_rounded,
          ),
          const SizedBox(height: 20),
          if (widget.historyError != null)
            _Notice(text: widget.historyError!, icon: Icons.cloud_off_outlined)
          else if (widget.historyLoading)
            const LinearProgressIndicator()
          else if (samples.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No history has been recorded yet.',
                style: TextStyle(color: _muted),
              ),
            )
          else if (width >= 700)
            DataTable(
              horizontalMargin: 0,
              columnSpacing: 16,
              headingRowHeight: 38,
              dataRowMinHeight: 54,
              dataRowMaxHeight: 66,
              columns: const [
                DataColumn(label: Text('TIME · PHT')),
                DataColumn(label: Text('TEMP')),
                DataColumn(label: Text('HUMIDITY')),
                DataColumn(label: Text('WIND')),
                DataColumn(label: Text('FLOOD STATUS')),
              ],
              headingTextStyle: const TextStyle(
                color: _muted,
                fontSize: 10,
                letterSpacing: .8,
                fontWeight: FontWeight.w700,
              ),
              dataTextStyle: const TextStyle(color: _ink, fontSize: 12),
              rows: samples
                  .map(
                    (reading) => DataRow(
                      cells: [
                        DataCell(Text(readingTime(reading.timestamp))),
                        DataCell(Text('${_value(reading.temperature)} °C')),
                        DataCell(Text('${_value(reading.humidity, 0)}%')),
                        DataCell(Text('${_value(reading.windSpeed)} m/s')),
                        DataCell(
                          Text(
                            reading.floodStatus.isEmpty
                                ? 'Not reported'
                                : reading.floodStatus,
                          ),
                        ),
                      ],
                    ),
                  )
                  .toList(),
            )
          else
            ...samples.map(
              (reading) => Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: Color(0xFFEDF1F5))),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      readingTime(reading.timestamp),
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 16,
                      runSpacing: 6,
                      children: [
                        Text('Temp  ${_value(reading.temperature)} °C'),
                        Text('Humidity  ${_value(reading.humidity, 0)}%'),
                        Text('Wind  ${_value(reading.windSpeed)} m/s'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Flood: ${reading.floodStatus.isEmpty ? 'Not reported' : reading.floodStatus}',
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Decorative contours are painted behind the content and never intercept taps.
class _OverviewBackdrop extends CustomPainter {
  const _OverviewBackdrop();

  @override
  void paint(Canvas canvas, Size size) {
    final glowCenter = Offset(size.width * .98, size.height * .1);
    final glowRadius = math.max(size.width * .5, 230.0);
    canvas.drawCircle(
      glowCenter,
      glowRadius,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x3039BDF3), Color(0x0039BDF3)],
        ).createShader(Rect.fromCircle(center: glowCenter, radius: glowRadius)),
    );

    final ringPaint = Paint()
      ..color = const Color(0x126FDCED)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final center = Offset(size.width + 28, size.height * .28);
    for (final radius in [85.0, 115.0, 150.0, 195.0]) {
      canvas.drawCircle(center, radius, ringPaint);
    }

    for (var i = 0; i < 4; i++) {
      final y = size.height * .76 + i * 19;
      final wave = Path()
        ..moveTo(-30, y)
        ..cubicTo(
          size.width * .28,
          y - 80,
          size.width * .56,
          y + 90,
          size.width + 35,
          y - 50,
        );
      canvas.drawPath(
        wave,
        Paint()
          ..color = Color.fromRGBO(113, 225, 226, .055 + i * .012)
          ..style = PaintingStyle.stroke
          ..strokeWidth = i == 0 ? 16 : 1,
      );
    }
    final dots = Paint()..color = const Color(0x225FE0E1);
    for (var x = 0; x < 6; x++) {
      for (var y = 0; y < 4; y++) {
        canvas.drawCircle(
          Offset(size.width - 26 - x * 13, size.height - 24 - y * 13),
          1.2,
          dots,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _OverviewBackdrop oldDelegate) => false;
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.text,
    required this.color,
    required this.icon,
    this.dark = false,
  });
  final String text;
  final Color color;
  final IconData icon;
  final bool dark;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(
      color: dark
          ? Colors.white.withValues(alpha: .08)
          : color.withValues(alpha: .07),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: color.withValues(alpha: .2)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFE0E8F0)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x040C2948),
          blurRadius: 18,
          offset: Offset(0, 6),
        ),
      ],
    ),
    child: child,
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle, this.icon);
  final String title, subtitle;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFFEDF4F9),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 20, color: _blue),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: _ink,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(color: _muted, fontSize: 11, height: 1.5),
            ),
          ],
        ),
      ),
    ],
  );
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.unit,
    required this.icon,
    required this.color,
    required this.caption,
  });
  final String label, value, unit, caption;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => _Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 23),
        const SizedBox(height: 16),
        Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 8),
        Text.rich(
          TextSpan(
            text: value,
            children: [
              TextSpan(
                text: unit.isEmpty ? '' : ' $unit',
                style: const TextStyle(
                  fontSize: 15,
                  color: _muted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          style: TextStyle(
            fontSize: unit.isEmpty ? 20 : 30,
            height: unit.isEmpty ? 1.8 : 1.2,
            color: _ink,
            fontWeight: FontWeight.w700,
            letterSpacing: -.6,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          caption,
          style: const TextStyle(color: _muted, fontSize: 10, height: 1.4),
        ),
      ],
    ),
  );
}

class _Number extends StatelessWidget {
  const _Number(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: _muted, fontSize: 10)),
      const SizedBox(height: 5),
      Text(
        value,
        style: const TextStyle(
          color: _ink,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}

class _Detail extends StatelessWidget {
  const _Detail(this.label, this.value, {this.color = _ink});
  final String label, value;
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 11),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: _muted, fontSize: 12),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.icon});
  final String text;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFF3F6FA),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: _muted, size: 17),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: _muted, fontSize: 11, height: 1.6),
          ),
        ),
      ],
    ),
  );
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.samples,
    required this.measure,
    required this.metric,
  });
  final List<WeatherReading> samples;
  final double? Function(WeatherReading) measure;
  final int metric;
  @override
  void paint(Canvas canvas, Size size) {
    final values = samples.map(measure).whereType<double>().toList();
    if (values.isEmpty) return;
    final minimum = values.reduce(math.min);
    final maximum = values.reduce(math.max);
    final margin = math.max((maximum - minimum) * .15, 1.0);
    final bottom = minimum - margin;
    final top = maximum + margin;
    const left = 40.0;
    final width = size.width - left - 8;
    final height = size.height - 12;
    for (var i = 0; i <= 3; i++) {
      final y = 6 + height * i / 3;
      canvas.drawLine(
        Offset(left, y),
        Offset(size.width, y),
        Paint()..color = const Color(0xFFEAF0F5),
      );
      final label = TextPainter(
        text: TextSpan(
          text: (top - (top - bottom) * i / 3).toStringAsFixed(1),
          style: const TextStyle(
            color: _muted,
            fontSize: 9,
            fontFamily: 'Roboto',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, Offset(0, y - label.height / 2));
    }
    final start = samples.first.timestamp!.millisecondsSinceEpoch;
    final duration = math.max(
      1,
      samples.last.timestamp!.millisecondsSinceEpoch - start,
    );
    var path = Path();
    Offset? first, last;
    void finish() {
      if (first == null || last == null) return;
      final fill = Path.from(path)
        ..lineTo(last!.dx, size.height)
        ..lineTo(first!.dx, size.height)
        ..close();
      canvas.drawPath(
        fill,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x302268DF), Color(0x022268DF)],
          ).createShader(Offset.zero & size),
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = _blue
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(last!, 3.5, Paint()..color = _blue);
      path = Path();
      first = null;
      last = null;
    }

    for (final sample in samples) {
      final value = measure(sample);
      if (value == null) {
        finish();
        continue;
      }
      final point = Offset(
        left +
            width *
                (sample.timestamp!.millisecondsSinceEpoch - start) /
                duration,
        6 + height * (top - value) / (top - bottom),
      );
      if (first == null) {
        path.moveTo(point.dx, point.dy);
        first = point;
      } else {
        path.lineTo(point.dx, point.dy);
      }
      last = point;
    }
    finish();
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) =>
      oldDelegate.samples != samples || oldDelegate.metric != metric;
}
