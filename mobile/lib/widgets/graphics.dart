import 'package:flutter/material.dart';

import '../data/app_store.dart';
import '../data/models.dart';
import 'common.dart';

/// A road seen from above. Material has no plain road icon.
class RoadIcon extends StatelessWidget {
  const RoadIcon({super.key, this.color, this.size});
  final Color? color;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return CustomPaint(
      size: Size.square(size ?? theme.size ?? 24),
      painter: _RoadPainter(color ?? theme.color ?? navy),
    );
  }
}

class _RoadPainter extends CustomPainter {
  const _RoadPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    for (final (x1, y1, x2, y2) in const [
      (8.0, 3.0, 3.0, 21.0),
      (16.0, 3.0, 21.0, 21.0),
      (12.0, 4.0, 12.0, 7.0),
      (12.0, 11.0, 12.0, 14.0),
      (12.0, 18.0, 12.0, 21.0),
    ]) {
      canvas.drawLine(Offset(x1, y1), Offset(x2, y2), paint);
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.color != color;
}

/// A map pin whose tip marks the exact place.
class MapPin extends StatelessWidget {
  const MapPin(this.status, {super.key});
  final Status status;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(38, 48),
    painter: _PinPainter(statusColor(status)),
    child: SizedBox(
      width: 38,
      height: 48,
      child: Align(
        alignment: const Alignment(0, -0.5),
        child: Icon(statusGlyph(status), color: Colors.white, size: 22),
      ),
    ),
  );
}

class _PinPainter extends CustomPainter {
  const _PinPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(19, 46)
      ..cubicTo(13, 38, 3, 30, 3, 19)
      ..arcToPoint(const Offset(35, 19), radius: const Radius.circular(16))
      ..cubicTo(35, 30, 25, 38, 19, 46)
      ..close();
    canvas
      ..drawShadow(path, Colors.black, 3, false)
      ..drawPath(path, Paint()..color = color)
      ..drawPath(
        path,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
  }

  @override
  bool shouldRepaint(_PinPainter old) => old.color != color;
}

/// A water post: a measured level against its limits, or a device's flood switches.
class WaterGauge extends StatelessWidget {
  const WaterGauge(this.sensor, {super.key});
  final Sensor sensor;

  static const _height = 116.0;

  @override
  Widget build(BuildContext context) {
    final reading = sensor.latest;
    final level = reading?.level;
    final alert = sensor.alertLevel, critical = sensor.criticalLevel;
    final wet = reading?.switchesWet;
    final status = StoreScope.of(context).shown(sensor.status);
    final color = status.code == 'normal' ? teal : statusColor(status);
    // Ends a little above Critical, so both limits are always visible.
    double at(double cm) =>
        (cm / (critical! * 1.3)).clamp(0.0, 1.0) * (_height - 4);

    final label = switch (null) {
      _ when reading == null => 'No readings yet',
      _ when level != null && alert != null && critical != null =>
        'Water level $level cm. Alert from $alert cm, Critical from $critical cm.',
      _ when wet != null => '$wet of 4 flood switches are wet.',
      _ => reading.label,
    };
    Widget mark(double cm, Color color) => Positioned(
      left: 26,
      bottom: at(cm) - 6,
      child: Row(
        children: [
          Container(width: 12, height: 2, color: color),
          const SizedBox(width: 3),
          // Fixed size: these are chart ticks, and the card repeats them as text.
          Text(
            cm.toStringAsFixed(cm % 1 == 0 ? 0 : 1),
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontSize: 12,
              height: 1.1,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: SizedBox(
        width: 66,
        height: _height,
        child: Stack(
          children: [
            Container(
              width: 34,
              height: _height,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(9),
              ),
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: navy, width: 2),
              ),
              child: sensor.usesSwitches
                  ? Padding(
                      padding: const EdgeInsets.all(5),
                      child: Column(
                        children: [
                          for (var i = 3; i >= 0; i--)
                            Expanded(
                              child: Container(
                                margin: const EdgeInsets.all(1.5),
                                decoration: BoxDecoration(
                                  color: wet != null && i < wet
                                      ? color
                                      : const Color(0xFFCBD5E1),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                        ],
                      ),
                    )
                  : level == null || critical == null
                  ? null
                  : Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        height: at(level) + 2,
                        decoration: BoxDecoration(
                          color: color,
                          border: const Border(
                            top: BorderSide(color: Colors.white54, width: 4),
                          ),
                        ),
                      ),
                    ),
            ),
            if (alert != null && critical != null) ...[
              mark(alert, const Color(0xFF92400E)),
              mark(critical, const Color(0xFF991B1B)),
            ],
          ],
        ),
      ),
    );
  }
}

/// A coloured circle with an icon, used at the start of list items.
class StatusDisc extends StatelessWidget {
  const StatusDisc({super.key, required this.color, required this.child});
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    child: IconTheme(
      data: const IconThemeData(color: Colors.white, size: 22),
      child: child,
    ),
  );
}

/// The river scene. Decorative: the text beside it always says the same thing.
class Scene extends StatelessWidget {
  const Scene(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/scene_$status.png',
    width: double.infinity,
    fit: BoxFit.cover,
    alignment: Alignment.bottomCenter,
    excludeFromSemantics: true,
  );
}
