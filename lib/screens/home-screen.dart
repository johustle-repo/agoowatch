import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../data/weather_feed.dart';
import '../widgets/live_dashboard.dart';
import '../widgets/responsive_app_shell.dart';
import '../widgets/advisories.dart';
import 'devices.dart';
import 'map-page.dart';
import 'report-screen.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final WeatherFeed _feed;

  @override
  void initState() {
    super.initState();
    _feed = WeatherFeed()..start();
  }

  @override
  void dispose() {
    _feed.dispose();
    super.dispose();
  }

  void _open(Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final name = FirebaseAuth.instance.currentUser?.displayName?.trim() ?? '';
    return ResponsiveAppShell(
      title: 'Overview',
      subtitle: 'AgooWatch / Weather & community monitoring',
      currentRoute: '/home',
      maxContentWidth: 1440,
      body: ListenableBuilder(
        listenable: _feed,
        builder: (context, _) => Column(
          children: [
            const CommunityAdvisories(),
            LiveDashboard(
              firstName: name.isEmpty
                  ? 'there'
                  : name.split(RegExp(r'\s+')).first,
              latest: _feed.latest,
              history: _feed.history,
              now: _feed.now,
              connected: _feed.connected,
              loading: _feed.loading,
              historyLoading: _feed.historyLoading,
              error: _feed.error,
              historyError: _feed.historyError,
              onMap: () => _open(const MapPageFlutterMap()),
              onReport: () => _open(const ReportsPage()),
              onDevices: () => _open(const DevicesPage()),
            ),
          ],
        ),
      ),
    );
  }
}
