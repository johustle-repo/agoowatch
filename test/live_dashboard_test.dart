import 'dart:io';
import 'dart:ui' as ui;

import 'package:flood_nav/data/weather_feed.dart';
import 'package:flood_nav/theme/app_theme.dart';
import 'package:flood_nav/widgets/live_dashboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 9, 19);
  final reading = WeatherReading.fromMap({
    'temperature': 0,
    'humidity': 0,
    'windSpeed': 0,
    'timestamp': '2026-09-17 18:51:04',
  });
  final history = List.generate(
    6,
    (index) => WeatherReading(
      temperature: 0,
      humidity: 0,
      windSpeed: 0,
      timestamp: reading.timestamp!.subtract(
        Duration(seconds: 5 * (5 - index)),
      ),
    ),
  );

  Future<void> pumpDashboard(
    WidgetTester tester,
    double width, {
    WeatherReading? latest,
    String? error,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = Size(width, 1000);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 1000),
              textScaler: TextScaler.linear(textScale),
            ),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: LiveDashboard(
                  now: now,
                  latest: latest ?? reading,
                  history: history,
                  connected: true,
                  error: error,
                  firstName: 'Jonathan',
                  onMap: () {},
                  onReport: () {},
                  onDevices: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  for (final width in [320.0, 390.0, 768.0, 1440.0]) {
    testWidgets(
      'dashboard fits ${width.toInt()}px and displays real zero readings',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await pumpDashboard(tester, width);
        expect(tester.takeException(), isNull);
        expect(find.text('Update overdue'), findsOneWidget);
        expect(find.text('Not reported'), findsWidgets);
        expect(find.text('PASSABLE'), findsNothing);
        await tester.scrollUntilVisible(find.text('Recent observations'), 400);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('new readings update metrics and chart selection works', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await pumpDashboard(tester, 1440);
    await pumpDashboard(
      tester,
      1440,
      latest: WeatherReading(temperature: 28.5, timestamp: now),
    );
    expect(find.textContaining('28.5', findRichText: true), findsOneWidget);
    expect(find.text('Update overdue'), findsNothing);
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Humidity'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Humidity'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Humidity'))
          .selected,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('access errors are visible and enlarged mobile text fits', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await pumpDashboard(
      tester,
      390,
      error: 'Sensor access unavailable',
      textScale: 1.5,
    );
    expect(find.text('Sensor access unavailable'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('capture desktop and mobile previews', (tester) async {
    if (!const bool.fromEnvironment('CAPTURE_DASHBOARD')) return;
    const fontDirectory = String.fromEnvironment('PREVIEW_FONT_DIR');
    for (final entry in {
      'Roboto': 'roboto-regular.ttf',
      'Ahem': 'roboto-regular.ttf',
      'MaterialIcons': 'materialicons-regular.otf',
    }.entries) {
      final font = File('$fontDirectory/${entry.value}');
      if (font.existsSync()) {
        final loader = FontLoader(entry.key)
          ..addFont(Future.value(ByteData.sublistView(font.readAsBytesSync())));
        await loader.load();
      }
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final width in [1440.0, 390.0]) {
      tester.view.physicalSize = Size(width, width > 1000 ? 1900 : 3300);
      tester.view.devicePixelRatio = 1;
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: RepaintBoundary(
            key: key,
            child: Scaffold(
              body: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: LiveDashboard(
                    now: now,
                    latest: reading,
                    history: history,
                    connected: true,
                    firstName: 'Jonathan',
                    onMap: () {},
                    onReport: () {},
                    onDevices: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('build/dashboard-previews/${width.toInt()}.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
      expect(tester.takeException(), isNull);
    }
  });
}
