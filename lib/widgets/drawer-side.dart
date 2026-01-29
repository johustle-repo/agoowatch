// lib/widgets/drawer.dart
import 'package:flood_nav/screens/abouts.dart';
import 'package:flood_nav/screens/devices.dart';
import 'package:flood_nav/screens/home-screen.dart';
import 'package:flood_nav/screens/map-page.dart';
import 'package:flood_nav/screens/report-screen.dart';
import 'package:flood_nav/screens/settings.dart';
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';

/// Compact, status-aware navigation drawer for FloodNav.
class FloodNavDrawer extends StatelessWidget {
  const FloodNavDrawer({
    super.key,
    this.currentRoute,
    this.appVersion,
  });

  /// The current route name to highlight the active item.
  final String? currentRoute;

  /// Optional app version shown in the footer.
  final String? appVersion;

  Stream<String?> get _floodStatusStream => FirebaseDatabase.instance
      .ref('latest_weather_data/floodStatus')
      .onValue
      .map((e) => e.snapshot.value?.toString());

  void _go(BuildContext context, String routeName) {
    final now = ModalRoute.of(context)?.settings.name;
    Navigator.pop(context);
    if (now != routeName) {
      Navigator.pushReplacementNamed(context, routeName);
    }
  }

  bool _isActive(String route) => currentRoute == route;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF0D1D50), Color(0xFF213B9A)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'FloodNav',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.map_rounded, color: Colors.white70, size: 16),
                      const SizedBox(width: 6),
                      const Text('Live Map',
                          style: TextStyle(color: Colors.white70, fontSize: 12)),
                      const Spacer(),
                      StreamBuilder<String?>(
                        stream: _floodStatusStream,
                        builder: (context, snap) =>
                            _StatusChip(compactText: true, status: (snap.data ?? '')),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Items
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  const SizedBox(height: 8),
                  _NavTile(
                    icon: Icons.home,
                    label: 'Home',
                    // selected: _isActive('/map') || _isActive('/'),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context)=>HomePage())),
                  ),
                  _NavTile(
                    icon: Icons.route_rounded,
                    label: 'Live Map',
                    selected: _isActive('/map') || _isActive('/'),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context)=>MapPageFlutterMap())),
                  ),
                  _NavTile(
                    icon: Icons.analytics_rounded,
                    label: 'Reports',
                    selected: _isActive('/reports'),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context)=>ReportsPage())),
                  ),
                  _NavTile(
                    icon: Icons.sensors_rounded,
                    label: 'Devices',
                    selected: _isActive('/devices'),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context)=>DevicesPage())),
                  ),
                  _NavTile(
                    icon: Icons.settings_rounded,
                    label: 'Settings',
                    selected: _isActive('/settings'),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context)=>SettingsPage())),
                  ),
                  _NavTile(
                    icon: Icons.info_outline_rounded,
                    label: 'About',
                    selected: _isActive('/about'),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context)=>AboutsPage())),
                  ),
                ],
              ),
            ),

            // Footer
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  const Icon(Icons.verified_user_outlined, size: 16, color: Colors.black45),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '© OpenStreetMap contributors',
                      style: TextStyle(fontSize: 11, color: Colors.black.withOpacity(.55)),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (appVersion != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      'v$appVersion',
                      style: const TextStyle(fontSize: 11, color: Colors.black45),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small list tile with compact spacing
class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.label,
    this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return ListTileTheme(
      dense: true,
      child: ListTile(
        leading: Icon(icon, size: 20, color: selected ? const Color(0xFF0D1D50) : Colors.black54),
        title: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? const Color(0xFF0D1D50) : Colors.black87,
          ),
        ),
        selected: selected,
        selectedTileColor: const Color(0xFFEAF0FF),
        horizontalTitleGap: 10,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}

/// Road status chip (same logic as your in-map pill, but compact)
class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status, this.compactText = false});

  final String status;
  final bool compactText;

  @override
  Widget build(BuildContext context) {
    final s = status.toUpperCase().trim();

    String label;
    Color color;
    IconData icon;

    if (s.contains('CRITICAL') || s.contains('DANGER') || s.contains('RED') || s.contains('NOT PASSABLE')) {
      label = 'NOT PASSABLE';
      color = Colors.red;
      icon = Icons.block;
    } else if (s.contains('ALERT') || s.contains('WATCH') || s.contains('ORANGE') || s.contains('YELLOW') || s.contains('CAUTION')) {
      label = 'USE CAUTION';
      color = Colors.orange;
      icon = Icons.warning_amber_rounded;
    } else if (s.contains('SAFE') || s.contains('OPEN') || s.contains('GREEN') || s.contains('NORMAL')) {
      label = 'PASSABLE';
      color = Colors.green;
      icon = Icons.check_circle_outline;
    } else {
      label = 'UNKNOWN';
      color = Colors.blueGrey;
      icon = Icons.info_outline;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(.12),
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          if (!compactText) const SizedBox(width: 6),
          if (!compactText)
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
        ],
      ),
    );
  }
}
