import '../data/weather_feed.dart';
// lib/widgets/drawer.dart

import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:flood_nav/screens/abouts.dart';
import 'package:flood_nav/screens/devices.dart';
import 'package:flood_nav/screens/home-screen.dart';
import 'package:flood_nav/screens/map-page.dart';
import 'package:flood_nav/screens/report-screen.dart';
import 'package:flood_nav/screens/settings.dart';
import 'package:flood_nav/screens/admin/admin_page.dart';

const Color _navy = Color(0xFF061536);
const Color _blue = Color(0xFF1687FF);
const Color _green = Color(0xFF72E184);

class FloodNavDrawer extends StatelessWidget {
  const FloodNavDrawer({super.key, this.currentRoute, this.appVersion});

  final String? currentRoute;
  final String? appVersion;

  // ===========================================================
  // FLOOD STATUS
  // ===========================================================

  Stream<String?> get _floodStatusStream {
    return FirebaseDatabase.instance.ref(StationPaths.latest).onValue.map((
      event,
    ) {
      final value = event.snapshot.value;
      return value is Map
          ? WeatherReading.fromMap(
              Map<Object?, Object?>.from(value),
            ).floodStatus
          : null;
    });
  }

  // ===========================================================
  // NAVIGATION
  // ===========================================================

  void _openPage(BuildContext context, Widget page, String route) {
    final scaffold = Scaffold.maybeOf(context);

    // A modal mobile drawer must close first. The persistent desktop sidebar
    // is not a route and must never pop the current page.
    if (scaffold?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }

    if (_isActive(route)) return;

    // Replace current top-level page instead of stacking pages.
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => page));
  }

  bool _isActive(String route) {
    return currentRoute == route;
  }

  // ===========================================================
  // BUILD
  // ===========================================================

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: _navy,
      child: SafeArea(
        child: Column(
          children: [
            // =================================================
            // BRAND
            // =================================================
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(.18),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Image.asset(
                      'images/logo.png',
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) {
                        return const Icon(Icons.route_rounded, color: _navy);
                      },
                    ),
                  ),

                  const SizedBox(width: 12),

                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AGOOWATCH',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .5,
                          ),
                        ),

                        SizedBox(height: 3),

                        Text(
                          'Community Safety Platform',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.white54, fontSize: 9),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Container(
              height: 1,
              margin: const EdgeInsets.symmetric(horizontal: 18),
              color: Colors.white.withOpacity(.08),
            ),

            const SizedBox(height: 17),

            // =================================================
            // FLOOD STATUS
            // =================================================
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: StreamBuilder<String?>(
                stream: _floodStatusStream,
                builder: (context, snapshot) {
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(.055),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withOpacity(.08)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.monitor_heart_outlined,
                          color: Colors.white70,
                          size: 18,
                        ),

                        const SizedBox(width: 9),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Current road status',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 9,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                snapshot.hasError
                                    ? 'Status unavailable'
                                    : snapshot.data?.trim().isNotEmpty == true
                                    ? snapshot.data!.trim()
                                    : 'Status not reported',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),

                        _StatusChip(
                          compactText: true,
                          status: snapshot.data ?? '',
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 20),

            // =================================================
            // NAVIGATION
            // =================================================
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                children: [
                  const _SectionLabel(text: 'OVERVIEW'),

                  _NavTile(
                    icon: Icons.dashboard_rounded,
                    label: 'Dashboard',
                    subtitle: 'Safety overview',
                    selected: _isActive('/home'),
                    onTap: () {
                      _openPage(context, const HomePage(), '/home');
                    },
                  ),

                  _NavTile(
                    icon: Icons.map_outlined,
                    label: 'Live Map',
                    subtitle: 'Routes and hazards',
                    selected: _isActive('/map') || _isActive('/'),
                    onTap: () {
                      _openPage(context, const MapPageFlutterMap(), '/map');
                    },
                  ),

                  const SizedBox(height: 16),

                  const _SectionLabel(text: 'MONITORING'),

                  _NavTile(
                    icon: Icons.analytics_rounded,
                    label: 'Reports',
                    subtitle: 'Community updates',
                    selected: _isActive('/reports'),
                    onTap: () {
                      _openPage(context, const ReportsPage(), '/reports');
                    },
                  ),

                  _NavTile(
                    icon: Icons.sensors_rounded,
                    label: 'Devices',
                    subtitle: 'Live sensor health',
                    selected: _isActive('/devices'),
                    onTap: () {
                      _openPage(context, const DevicesPage(), '/devices');
                    },
                  ),

                  const SizedBox(height: 16),

                  const _SectionLabel(text: 'SYSTEM'),
                  if (FirebaseAuth.instance.currentUser != null)
                    StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      stream: FirebaseFirestore.instance
                          .doc(
                            'access/${FirebaseAuth.instance.currentUser!.uid}',
                          )
                          .snapshots(),
                      builder: (context, snapshot) {
                        final access = snapshot.data?.data();
                        if (access?['role'] != 'admin' ||
                            access?['status'] != 'active')
                          return const SizedBox.shrink();
                        return _NavTile(
                          icon: Icons.admin_panel_settings_outlined,
                          label: 'Administration',
                          subtitle: 'Community operations',
                          selected: _isActive('/admin'),
                          onTap: () =>
                              _openPage(context, const AdminPage(), '/admin'),
                        );
                      },
                    ),

                  _NavTile(
                    icon: Icons.settings_outlined,
                    label: 'Settings',
                    subtitle: 'Account and routing',
                    selected: _isActive('/settings'),
                    onTap: () {
                      _openPage(context, const SettingsPage(), '/settings');
                    },
                  ),

                  _NavTile(
                    icon: Icons.info_outline_rounded,
                    label: 'About',
                    subtitle: 'App information',
                    selected: _isActive('/about'),
                    onTap: () {
                      _openPage(context, const AboutsPage(), '/about');
                    },
                  ),
                ],
              ),
            ),

            // =================================================
            // FOOTER
            // =================================================
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(.055),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withOpacity(.08)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: _green,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(color: Color(0x5572E184), blurRadius: 8),
                        ],
                      ),
                    ),

                    const SizedBox(width: 9),

                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'AgooWatch',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),

                          SizedBox(height: 2),

                          Text(
                            'OpenStreetMap powered',
                            style: TextStyle(
                              color: Colors.white38,
                              fontSize: 8,
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (appVersion != null)
                      Text(
                        'v$appVersion',
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 8,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 18),
              child: _AccountPanel(),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountPanel extends StatelessWidget {
  const _AccountPanel();

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const SizedBox.shrink();

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        final name = (data?['fullName'] ?? user.displayName ?? 'AGOOWATCH user')
            .toString()
            .trim();
        final role = (data?['role'] ?? 'user').toString().toLowerCase();
        final initial = name.isEmpty
            ? '?'
            : name.characters.first.toUpperCase();

        return Container(
          padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .06),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: .09)),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: role == 'admin' ? _blue : Colors.white12,
                foregroundColor: Colors.white,
                child: Text(
                  initial,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? 'AGOOWATCH user' : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (role == 'admin') ...[
                          const Icon(
                            Icons.verified_user_rounded,
                            size: 11,
                            color: _green,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          role == 'admin'
                              ? 'Administrator'
                              : 'Community member',
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 8.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Sign out',
                visualDensity: VisualDensity.compact,
                onPressed: FirebaseAuth.instance.signOut,
                icon: const Icon(
                  Icons.logout_rounded,
                  size: 17,
                  color: Colors.white54,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// =============================================================
// SECTION LABEL
// =============================================================

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(11, 5, 11, 7),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white38,
          fontSize: 8,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.35,
        ),
      ),
    );
  }
}

// =============================================================
// NAVIGATION TILE
// =============================================================

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: selected
                  ? Colors.white.withOpacity(.11)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Container(
                  width: 33,
                  height: 33,
                  decoration: BoxDecoration(
                    color: selected
                        ? _blue.withOpacity(.24)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    icon,
                    size: 18,
                    color: selected ? Colors.white : Colors.white60,
                  ),
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          color: selected ? Colors.white : Colors.white70,
                          fontSize: 11.5,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: selected ? Colors.white54 : Colors.white30,
                          fontSize: 8.5,
                        ),
                      ),
                    ],
                  ),
                ),

                Icon(
                  selected
                      ? Icons.chevron_right_rounded
                      : Icons.arrow_forward_ios_rounded,
                  size: selected ? 18 : 11,
                  color: selected ? _green : Colors.white24,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================
// STATUS CHIP
// =============================================================

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status, this.compactText = false});

  final String status;
  final bool compactText;

  @override
  Widget build(BuildContext context) {
    final String value = status.toUpperCase().trim();

    late String label;
    late Color color;
    late IconData icon;

    if (value.contains('CRITICAL') ||
        value.contains('DANGER') ||
        value.contains('RED') ||
        value.contains('NOT PASSABLE')) {
      label = 'NOT PASSABLE';
      color = Colors.red;
      icon = Icons.block_rounded;
    } else if (value.contains('ALERT') ||
        value.contains('WATCH') ||
        value.contains('ORANGE') ||
        value.contains('YELLOW') ||
        value.contains('CAUTION')) {
      label = 'USE CAUTION';
      color = Colors.orange;
      icon = Icons.warning_amber_rounded;
    } else if (value.contains('SAFE') ||
        value.contains('OPEN') ||
        value.contains('GREEN') ||
        value.contains('NORMAL')) {
      label = 'PASSABLE';
      color = Colors.green;
      icon = Icons.check_circle_outline_rounded;
    } else {
      label = 'UNKNOWN';
      color = Colors.blueGrey;
      icon = Icons.info_outline_rounded;
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compactText ? 7 : 9,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(.13),
        border: Border.all(color: color.withOpacity(.65)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),

          if (!compactText) ...[
            const SizedBox(width: 6),

            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 9,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
