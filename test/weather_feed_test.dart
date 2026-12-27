import 'package:flutter_test/flutter_test.dart';
import 'package:flood_nav/data/weather_feed.dart';

void main() {
  test(
    'device latest schema maps measurements and prefers the PHT timestamp',
    () {
      final reading = WeatherReading.fromMap({
        'device': 'sensor-node-01',
        'temperature': 31,
        'humidity': 62,
        'flood': 'NO FLOOD',
        'rain': 'LIGHT RAIN',
        'wind_speed': 0.156403,
        'wind_direction': 'NorthWest',
        'timestamp': '2026-09-19 18:15:48',
        'timestamps': '2026-09-19 18:15:48',
        'ts': 1789841749,
      });
      expect(reading.temperature, 31);
      expect(reading.humidity, 62);
      expect(reading.floodStatus, 'NO FLOOD');
      expect(reading.rainStatus, 'LIGHT RAIN');
      expect(reading.windSpeed, 0.156403);
      expect(reading.windDirection, 'NorthWest');
      expect(reading.timestamp, DateTime.utc(2026, 9, 19, 10, 15, 48));
      expect(StationPaths.latest, 'devices/sensor-node-01/latest');
      expect(StationPaths.history, 'devices/sensor-node-01/history');
    },
  );
  test('device timestamp aliases and push-key history are supported', () {
    expect(
      WeatherReading.fromMap({
        'timestamp': 'invalid',
        'timestamps': '2026-09-19 18:15:48',
      }).timestamp,
      DateTime.utc(2026, 9, 19, 10, 15, 48),
    );
    expect(
      WeatherReading.fromMap({'ts': 1789841749}).timestamp,
      sensorTime(1789841749),
    );
    final rows = WeatherReading.history({
      '-second': {
        'temperature': 31,
        'wind_speed': 0.156403,
        'timestamp': '2026-09-19 18:15:48',
      },
      '-first': {
        'temperature': 30.9,
        'wind_speed': 0.078201,
        'timestamp': '2026-09-19 18:15:43',
      },
    });
    expect(rows.map((r) => r.temperature), [30.9, 31]);
    expect(rows.last.windSpeed, 0.156403);
    expect(sensorTime(1e25), isNull);
  });
  test('matches actual sensor schema without inventing a safe status', () {
    final reading = WeatherReading.fromMap({
      'temperature': 0,
      'humidity': 0,
      'windSpeed': 0,
      'floodStatus': '',
      'rainStatus': '',
      'windDirection': '',
      'timestamp': '2026-09-17 18:51:04',
    });
    expect(reading.temperature, 0);
    expect(reading.humidity, 0);
    expect(reading.floodStatus, isEmpty);
    expect(reading.timestamp, DateTime.utc(2026, 9, 17, 10, 51, 4));
    expect(reading.isFresh(DateTime.utc(2026, 9, 19)), isFalse);
  });

  test('missing, invalid and non-finite measurements stay unavailable', () {
    final reading = WeatherReading.fromMap({
      'temperature': 'invalid',
      'humidity': 'NaN',
    });
    expect(reading.temperature, isNull);
    expect(reading.humidity, isNull);
    expect(reading.windSpeed, isNull);
    expect(reading.timestamp, isNull);
  });

  test('supports numeric measurements and epoch seconds/milliseconds', () {
    expect(WeatherReading.fromMap({'temperature': '28.5'}).temperature, 28.5);
    expect(sensorTime(1789642264), sensorTime('1789642264000'));
    expect(
      sensorTime('2026-09-17T10:51:04Z'),
      sensorTime('2026-09-17 18:51:04'),
    );
  });

  test('history ignores malformed records and sorts by sensor timestamp', () {
    final history = WeatherReading.history({
      'a': {'temperature': 29, 'timestamp': '2026-09-17 18:51:04'},
      'b': {'temperature': 28, 'timestamp': '2026-09-17 18:50:04'},
      'c': {'timestamp': 'bad'},
      'd': 42,
    });
    expect(history.map((item) => item.temperature), [28, 29]);
    expect(WeatherReading.history(null), isEmpty);
  });

  test('freshness expires and rejects unverified future timestamps', () {
    final now = DateTime.utc(2026, 9, 19, 10);
    expect(WeatherReading(timestamp: now).isFresh(now), isTrue);
    expect(
      WeatherReading(
        timestamp: now.subtract(const Duration(minutes: 6)),
      ).isFresh(now),
      isFalse,
    );
    expect(
      WeatherReading(timestamp: now.add(const Duration(hours: 1))).isFresh(now),
      isFalse,
    );
    expect(const WeatherReading().isFresh(now), isFalse);
  });
}
