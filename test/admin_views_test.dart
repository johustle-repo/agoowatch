import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flood_nav/theme/app_theme.dart';
import 'package:flood_nav/screens/admin/admin_views.dart';

final _roads = <AdminRecord>[
  {
    'id': 'r1',
    'name': 'Riverside Road',
    'source': 'sites',
    'lat': 16.04,
    'lng': 120.34,
    'status': 'CRITICAL',
    'updatedAt': 1789776000000,
  },
  {
    'id': 'r2',
    'name': 'Market Access Road',
    'source': 'segments',
    'lat': 16.03,
    'lng': 120.33,
    'status': 'GREEN',
    'updatedAt': 1789776000000,
  },
  {
    'id': 'r3',
    'name': 'Coastal Junction',
    'source': 'segments',
    'lat': 16.05,
    'lng': 120.35,
    'status': 'YELLOW',
    'updatedAt': 1789776000000,
  },
  {
    'id': 'r4',
    'name': 'North Station',
    'source': 'sites',
    'lat': 16.06,
    'lng': 120.36,
  },
];
final _reports = <AdminRecord>[
  {
    'id': 'q1',
    'road': 'Riverside Road',
    'note': 'Water is covering the low-lying section near the junction.',
    'status': 'NOTPASSABLE',
    'reviewStatus': 'pending',
    'ts': 1789776000000,
    'lat': 16.04,
    'lng': 120.34,
  },
  {
    'id': 'q2',
    'road': 'Coastal Junction',
    'note': 'Light flooding; approach with caution.',
    'status': 'CAUTION',
    'reviewStatus': 'approved',
    'ts': 1789775000000,
    'lat': 16.05,
    'lng': 120.35,
  },
];
final _users = <AdminRecord>[
  {
    'uid': 'owner',
    'displayName': 'Mara Santos',
    'email': 'mara@example.test',
    'role': 'admin',
    'status': 'active',
    'emailVerified': true,
  },
  {
    'uid': 'member',
    'displayName': 'Luis Reyes',
    'email': 'luis@example.test',
    'role': 'user',
    'status': 'active',
    'emailVerified': true,
  },
  {
    'uid': 'suspended',
    'displayName': 'Ana Cruz',
    'email': 'ana@example.test',
    'role': 'user',
    'status': 'suspended',
    'emailVerified': false,
  },
];

Widget _view(int index) => switch (index) {
  1 => AdminUsersView(
    users: _users,
    loading: false,
    readOnly: false,
    profileSource: false,
    currentUid: 'owner',
    onRefresh: () {},
    onChange: (_, __) {},
  ),
  2 => AdminReportsView(
    reports: _reports,
    readOnly: false,
    onReview: (_, __) {},
    onPublish: (_) {},
  ),
  3 => AdminRoadsView(
    roads: _roads,
    readOnly: false,
    onEdit: (_, __) {},
    onAdd: (_) {},
    onMap: () {},
  ),
  _ => AdminOverviewView(
    reports: _reports,
    roads: _roads,
    userCount: 3,
    onSection: (_) {},
    onDevices: () {},
  ),
};

Future<void> _pump(
  WidgetTester tester,
  Widget child,
  double width, {
  double scale = 1,
}) async {
  tester.view.physicalSize = Size(width, 1200);
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(
            size: Size(width, 1200),
            textScaler: TextScaler.linear(scale),
          ),
          child: SingleChildScrollView(
            child: Padding(padding: const EdgeInsets.all(16), child: child),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  for (final width in [320.0, 768.0, 1440.0]) {
    for (var i = 0; i < 4; i++) {
      testWidgets('admin view $i fits ${width.toInt()}px', (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await _pump(
          tester,
          Column(
            children: [
              AdminHero(onMap: () {}, onReports: () {}),
              const SizedBox(height: 16),
              AdminSectionTabs(selected: i, onSelect: (_) {}),
              const SizedBox(height: 20),
              _view(i),
            ],
          ),
          width,
        );
        expect(tester.takeException(), isNull);
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -900),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      });
    }
  }
  test(
    'unknown roads are never counted as passable and legacy classifications normalize',
    () {
      expect(roadCondition({}), 'Not reported');
      expect(roadCondition({'status': 'NOTPASSABLE'}), 'Restricted');
      expect(roadCondition({'status': 'GREEN'}), 'Passable');
      expect(roadCondition({'status': 'YELLOW'}), 'Caution');
      expect(
        roadCondition({'status': 'NORMAL', 'floodLevel': 'CRITICAL'}),
        'Restricted',
      );
      expect(adminDate(double.infinity), isNull);
    },
  );
  testWidgets(
    'user search filters directory and own privilege changes stay disabled',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _pump(tester, _view(1), 1440);
      await tester.enterText(find.byType(TextField), 'mara');
      await tester.pump();
      expect(find.text('Mara Santos'), findsOneWidget);
      expect(find.text('Luis Reyes'), findsNothing);
      await tester.tap(find.byTooltip('Manage Mara Santos'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<PopupMenuItem<String>>(
              find.widgetWithText(PopupMenuItem<String>, 'Change to member'),
            )
            .enabled,
        isFalse,
      );
      expect(
        tester
            .widget<PopupMenuItem<String>>(
              find.widgetWithText(PopupMenuItem<String>, 'Suspend account'),
            )
            .enabled,
        isFalse,
      );
    },
  );
  testWidgets(
    'report actions target the selected record and read-only actions are disabled',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      String? reviewed;
      await _pump(
        tester,
        AdminReportsView(
          reports: _reports,
          readOnly: false,
          onReview: (r, s) => reviewed = '${r['id']}:$s',
          onPublish: (_) {},
        ),
        1440,
      );
      await tester.enterText(find.byType(TextField), 'Riverside');
      await tester.pump();
      expect(find.text('Coastal Junction'), findsNothing);
      await tester.tap(find.widgetWithText(TextButton, 'Approve'));
      expect(reviewed, 'q1:approved');
      await _pump(
        tester,
        AdminReportsView(
          reports: _reports,
          readOnly: true,
          onReview: (_, __) {},
          onPublish: (_) {},
        ),
        1440,
      );
      expect(
        tester
            .widget<TextButton>(
              find.widgetWithText(TextButton, 'Approve').first,
            )
            .onPressed,
        isNull,
      );
    },
  );
  testWidgets('road search and management preserve the location source', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    String? edited;
    await _pump(
      tester,
      AdminRoadsView(
        roads: _roads,
        readOnly: false,
        onEdit: (r, source) => edited = '${r['id']}:$source',
        onAdd: (_) {},
        onMap: () {},
      ),
      1440,
    );
    await tester.enterText(find.byType(TextField), 'Market');
    await tester.pump();
    expect(find.text('Riverside Road'), findsNothing);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Manage'));
    expect(edited, 'r2:segments');
  });
  testWidgets('empty road overview has no invented safety percentage', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _pump(tester, const RoadDistribution(roads: []), 390, scale: 1.4);
    expect(find.text('100%'), findsNothing);
    expect(find.text('—'), findsNWidgets(4));
    expect(tester.takeException(), isNull);
  });
  testWidgets('capture admin design previews', (tester) async {
    if (!const bool.fromEnvironment('CAPTURE_ADMIN')) return;
    const fontDirectory = String.fromEnvironment('PREVIEW_FONT_DIR');
    for (final entry in {
      'Roboto': 'roboto-regular.ttf',
      'Ahem': 'roboto-regular.ttf',
      'MaterialIcons': 'materialicons-regular.otf',
    }.entries) {
      final file = File('$fontDirectory/${entry.value}');
      if (file.existsSync()) {
        final loader = FontLoader(entry.key)
          ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
        await loader.load();
      }
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final width in [1280.0, 390.0]) {
      for (var i = 0; i < 4; i++) {
        tester.view.physicalSize = Size(width, width > 1000 ? 1550 : 3300);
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
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AdminHero(onMap: () {}, onReports: () {}),
                        const SizedBox(height: 20),
                        AdminSectionTabs(selected: i, onSelect: (_) {}),
                        const SizedBox(height: 24),
                        _view(i),
                      ],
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
          final file = File('build/admin-previews/${width.toInt()}-$i.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
        expect(tester.takeException(), isNull);
      }
    }
  });
}
