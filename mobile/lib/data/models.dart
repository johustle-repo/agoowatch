import 'package:latlong2/latlong.dart';

DateTime? _time(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toUtc() : null;
double? _optional(Object? value) => value is num ? value.toDouble() : null;
double _number(Object? value) => (value as num).toDouble();
List<LatLng> _line(Object? value) => [
  for (final point in value as List)
    LatLng(_number(point[0]), _number(point[1])),
];

class Status {
  const Status(this.code, this.label);
  static const unknown = Status('unknown', 'Unknown');
  final String code, label;

  bool get isSafe => code == 'normal' || code == 'clear';
  bool get isAffected => code == 'potentially_unsafe' || code == 'impassable';
}

class Reading {
  Reading.fromJson(Map<String, dynamic> json)
    : level = _optional(json['water_level_cm']),
      label = json['level_label'] ?? '${json['water_level_cm']} cm',
      status = Status(json['status'], json['status_label']),
      recordedAt = _time(json['recorded_at']),
      switchesWet = json['switches_wet'],
      isDemo = json['is_demo'] == true;

  /// How many of the device's four flood switches are wet, if it has them.
  final int? switchesWet;

  /// Null when the device reports flood states instead of a height.
  final double? level;
  final String label;
  final Status status;
  final DateTime? recordedAt;
  final bool isDemo;
}

class Sensor {
  Sensor.fromJson(Map<String, dynamic> json)
    : id = json['id'],
      code = json['code'],
      name = json['name'],
      position = LatLng(_number(json['latitude']), _number(json['longitude'])),
      status = Status(json['status'], json['status_label']),
      isDemo = json['is_demo'] == true,
      isStale = json['is_stale'] == true,
      usesSwitches = json['uses_flood_switches'] == true,
      alertLevel = _optional(json['threshold']?['alert_level_cm']),
      criticalLevel = _optional(json['threshold']?['critical_level_cm']),
      latest = json['latest_reading'] == null
          ? null
          : Reading.fromJson(json['latest_reading']);
  final int id;
  final String code, name;
  final LatLng position;
  final Status status;
  final bool isDemo, isStale, usesSwitches;

  /// Null when no flood threshold is configured.
  final double? alertLevel, criticalLevel;
  final Reading? latest;
}

class Road {
  Road.fromJson(Map<String, dynamic> json)
    : id = json['id'],
      name = json['name'],
      reason = json['reason'],
      geometry = _line(json['geometry']),
      status = Status(json['status'], json['status_label']),
      evidenceAt = _time(json['evidence_at']),
      isDemo = json['is_demo'] == true;
  final int id;
  final String name, reason;
  final List<LatLng> geometry;
  final Status status;
  final DateTime? evidenceAt;
  final bool isDemo;
}

class FloodAlert {
  FloodAlert.fromJson(Map<String, dynamic> json)
    : id = json['id'],
      title = json['title'],
      message = json['message'],
      source = json['source'],
      level = Status(json['level'], json['level_label']),
      isDemo = json['is_demo'] == true,
      isActive = json['is_active'] == true,
      startedAt = _time(json['started_at']),
      resolvedAt = _time(json['resolved_at']);
  final int id;
  final String title, message, source;
  final Status level;
  final bool isDemo, isActive;
  final DateTime? startedAt, resolvedAt;
}

class RouteOption {
  RouteOption.fromJson(Map<String, dynamic> json)
    : name = json['name'],
      roads = List<String>.from(json['roads']),
      geometry = _line(json['geometry']),
      distanceM = json['distance_m'],
      isDemo = json['is_demo'] == true;
  final String name;
  final List<String> roads;
  final List<LatLng> geometry;
  final int distanceM;
  final bool isDemo;
}

class RoadDetail {
  RoadDetail.fromJson(Map<String, dynamic> json)
    : road = Road.fromJson(json),
      message = json['alternatives']['message'],
      routes = [
        for (final route in json['alternatives']['routes'])
          RouteOption.fromJson(route),
      ];
  final Road road;
  final String message;
  final List<RouteOption> routes;
}

class Dashboard {
  Dashboard.fromJson(Map<String, dynamic> json)
    : sensors = [for (final s in json['sensors']) Sensor.fromJson(s)],
      roads = [for (final r in json['roads']) Road.fromJson(r)],
      alerts = [for (final a in json['active_alerts']) FloodAlert.fromJson(a)];
  final List<Sensor> sensors;
  final List<Road> roads;
  final List<FloodAlert> alerts;
}

class Account {
  Account.fromJson(Map<String, dynamic> json)
    : name = json['name'],
      email = json['email'],
      role = json['role'];
  final String name, email, role;
  bool get canReport => role == 'staff' || role == 'admin';
  String get roleLabel => switch (role) {
    'admin' => 'Administrator',
    'staff' => 'Responder / staff',
    _ => 'Public user',
  };
}

class RoadReport {
  RoadReport.fromJson(Map<String, dynamic> json)
    : roadId = json['road']['id'],
      roadName = json['road']['name'],
      isDemo = json['road']['is_demo'] == true,
      note = json['note'] ?? '',
      author = json['reported_by'] ?? 'A removed user',
      createdAt = _time(json['created_at']),
      condition = switch (json['condition']) {
        'passable' => const Status('clear', 'Passable'),
        'caution' => const Status('potentially_unsafe', 'Caution'),
        'impassable' => const Status('impassable', 'Impassable'),
        _ => Status.unknown,
      };
  final int roadId;
  final String roadName, note, author;
  final Status condition;
  final DateTime? createdAt;
  final bool isDemo;
}

class AdminTask {
  AdminTask.fromJson(Map<String, dynamic> json)
    : count = json['count'],
      title = json['title'],
      detail = json['detail'];
  final int count;
  final String title, detail;
}

class AdminOverview {
  AdminOverview.fromJson(Map<String, dynamic> json)
    : tasks = [for (final t in json['tasks']) AdminTask.fromJson(t)],
      reports = [
        for (final r in json['recent_reports']) RoadReport.fromJson(r),
      ];
  final List<AdminTask> tasks;
  final List<RoadReport> reports;
}
