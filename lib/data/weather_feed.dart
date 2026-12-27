import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

abstract final class StationPaths {
  static const deviceId = 'sensor-node-01';
  static const latest = 'devices/$deviceId/latest';
  static const history = 'devices/$deviceId/history';
}

/// Sensor timestamps without a timezone are produced in Philippine local time.
DateTime? sensorTime(Object? value) {
  if (value == null) return null;
  final number = num.tryParse(value.toString());
  if (number != null && number.isFinite) {
    final valueMs = number.abs() < 100000000000 ? number * 1000 : number;
    if (valueMs.abs() > 8640000000000000) return null;
    final milliseconds = number.abs() < 100000000000
        ? (number * 1000).round()
        : number.round();
    return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
  }
  var text = value.toString().trim().replaceFirst(' ', 'T');
  if (!RegExp(r'(Z|[+-]\d{2}:?\d{2})$').hasMatch(text)) {
    text = '$text+08:00';
  }
  return DateTime.tryParse(text)?.toUtc();
}

class WeatherReading {
  const WeatherReading({
    this.temperature,
    this.humidity,
    this.windSpeed,
    this.floodStatus = '',
    this.rainStatus = '',
    this.windDirection = '',
    this.timestamp,
  });

  final double? temperature, humidity, windSpeed;
  final String floodStatus, rainStatus, windDirection;
  final DateTime? timestamp;

  factory WeatherReading.fromMap(Map<Object?, Object?> map) {
    double? number(Object? value) {
      final parsed = double.tryParse(value?.toString() ?? '');
      return parsed != null && parsed.isFinite ? parsed : null;
    }

    return WeatherReading(
      temperature: number(map['temperature']),
      humidity: number(map['humidity']),
      windSpeed: number(map['wind_speed'] ?? map['windSpeed']),
      floodStatus: (map['flood'] ?? map['floodStatus'] ?? '').toString().trim(),
      rainStatus: (map['rain'] ?? map['rainStatus'] ?? '').toString().trim(),
      windDirection: (map['wind_direction'] ?? map['windDirection'] ?? '')
          .toString()
          .trim(),
      timestamp:
          sensorTime(map['timestamp']) ??
          sensorTime(map['timestamps']) ??
          sensorTime(map['ts']),
    );
  }

  bool isFresh(DateTime now) {
    final time = timestamp;
    if (time == null) return false;
    final age = now.difference(time);
    return age >= const Duration(minutes: -1) &&
        age <= const Duration(minutes: 5);
  }

  static List<WeatherReading> history(Object? value) {
    if (value is! Map) return [];
    final readings = value.values
        .whereType<Map>()
        .map((entry) {
          return WeatherReading.fromMap(Map<Object?, Object?>.from(entry));
        })
        .where((reading) => reading.timestamp != null)
        .toList();
    readings.sort((a, b) => a.timestamp!.compareTo(b.timestamp!));
    return readings;
  }
}

class WeatherFeed extends ChangeNotifier {
  WeatherFeed({FirebaseDatabase? database})
    : _database = database ?? FirebaseDatabase.instance;

  final FirebaseDatabase _database;
  final List<StreamSubscription<DatabaseEvent>> _subscriptions = [];
  Timer? _clock;
  WeatherReading? latest;
  List<WeatherReading> history = [];
  bool connected = false;
  bool loading = true;
  bool historyLoading = true;
  String? error;
  String? historyError;
  DateTime now = DateTime.now().toUtc();

  void start() {
    if (_subscriptions.isNotEmpty) return;
    _subscriptions.add(
      _database
          .ref('.info/connected')
          .onValue
          .listen(
            (event) {
              connected = event.snapshot.value == true;
              notifyListeners();
            },
            onError: (Object _) {
              connected = false;
              notifyListeners();
            },
          ),
    );
    _subscriptions.add(
      _database
          .ref(StationPaths.latest)
          .onValue
          .listen(
            (event) {
              final value = event.snapshot.value;
              latest = value is Map && value.isNotEmpty
                  ? WeatherReading.fromMap(Map<Object?, Object?>.from(value))
                  : null;
              loading = false;
              error = null;
              now = DateTime.now().toUtc();
              notifyListeners();
            },
            onError: (Object _) {
              loading = false;
              error =
                  'Unable to read sensor data. Check your connection and database access.';
              notifyListeners();
            },
          ),
    );
    _subscriptions.add(
      _database
          .ref(StationPaths.history)
          .orderByKey()
          .limitToLast(60)
          .onValue
          .listen(
            (event) {
              history = WeatherReading.history(event.snapshot.value);
              historyLoading = false;
              historyError = null;
              notifyListeners();
            },
            onError: (Object _) {
              historyLoading = false;
              historyError =
                  'Weather history is unavailable. Check database access.';
              notifyListeners();
            },
          ),
    );
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      now = DateTime.now().toUtc();
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    super.dispose();
  }
}
