// lib/screens/abouts.dart
//
// FloodNav — About page (fixed build-number name)

import 'package:flood_nav/auths/verify-email.dart';
import 'package:flood_nav/widgets/drawer-side.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class AboutsPage extends StatefulWidget {
  static const routeName = '/about';
  const AboutsPage({super.key});

  @override
  State<AboutsPage> createState() => _AboutsPageState();
}

class _AboutsPageState extends State<AboutsPage> {
  String _version = '';
  String _buildNumber = '';

  @override
  void initState() {
    super.initState();
    _loadInfo();
  }

  Future<void> _loadInfo() async {
    final info = await PackageInfo.fromPlatform();
    setState(() {
      _version = info.version;
      _buildNumber = info.buildNumber;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: const TextScaler.linear(0.94)),
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'About FloodNav',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: kNavy,
          iconTheme: IconThemeData(color: Colors.white),
        ),
        drawer: FloodNavDrawer(),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          children: [
            _HeaderCard(version: _version, buildNumber: _buildNumber),
            const SizedBox(height: 12),
            _Section(
              title: 'Links',
              children: const [
                _LinkTile(
                  icon: Icons.public,
                  title: 'Website',
                  url: 'https://example.com/floodnav',
                ),
                _LinkTile(
                  icon: Icons.privacy_tip_outlined,
                  title: 'Privacy Policy',
                  url: 'https://example.com/floodnav/privacy',
                ),
                _LinkTile(
                  icon: Icons.gavel_outlined,
                  title: 'Terms of Use',
                  url: 'https://example.com/floodnav/terms',
                ),
                _LinkTile(
                  icon: Icons.email_outlined,
                  title: 'Support',
                  url: 'mailto:support@example.com?subject=FloodNav%20Support',
                ),
              ],
            ),
            const SizedBox(height: 12),
            _Section(
              title: 'Acknowledgements',
              children: const [
                ListTile(
                  leading: Icon(Icons.map_outlined),
                  title: Text('Map data © OpenStreetMap contributors'),
                  subtitle: Text('Rendered with flutter_map and OSM tiles'),
                ),
                ListTile(
                  leading: Icon(Icons.route_outlined),
                  title: Text('Routing'),
                  subtitle: Text(
                    'OSRM demo server for development.\n'
                    'For production, use your own OSRM or a provider (OpenRouteService / MapTiler Directions).',
                  ),
                ),
                ListTile(
                  leading: Icon(Icons.cloud_outlined),
                  title: Text('Cloud & Realtime'),
                  subtitle: Text('Firebase (Auth, Realtime Database)'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _Section(
              title: 'Open source licenses',
              children: [
                ListTile(
                  leading: const Icon(Icons.article_outlined),
                  title: const Text('View licenses'),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'FloodNav',
                    applicationVersion: _version.isEmpty
                        ? null
                        : 'v$_version ($_buildNumber)',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/* --------- Pieces --------- */

class _HeaderCard extends StatelessWidget {
  final String version;
  final String buildNumber; // renamed

  const _HeaderCard({required this.version, required this.buildNumber});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            blurRadius: 10,
            color: Color(0x10000000),
            offset: Offset(0, 4),
          ),
        ],
        border: Border.all(color: const Color(0x11000000)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: theme.colorScheme.primary.withOpacity(.1),
            child: Icon(
              Icons.water_damage_rounded,
              size: 28,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'FloodNav',
                  style: theme.textTheme.titleLarge!.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  (version.isEmpty && buildNumber.isEmpty)
                      ? 'Loading…'
                      : 'Version $version (build $buildNumber)',
                  style: theme.textTheme.bodySmall!.copyWith(
                    color: Colors.black54,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Section({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            blurRadius: 10,
            color: Color(0x10000000),
            offset: Offset(0, 4),
          ),
        ],
        border: Border.all(color: const Color(0x11000000)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          const Divider(height: 8),
          ...children,
        ],
      ),
    );
  }
}

class _LinkTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String url;
  const _LinkTile({required this.icon, required this.title, required this.url});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      trailing: const Icon(Icons.open_in_new_rounded, size: 18),
      onTap: () async {
        final uri = Uri.parse(url);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        } else {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Could not open $title')));
        }
      },
    );
  }
}
