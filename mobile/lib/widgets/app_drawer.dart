import 'package:flutter/material.dart';

import '../data/app_store.dart';
import '../data/models.dart';
import 'common.dart';
import 'graphics.dart';

enum AppPage {
  tasks(Icon(Icons.checklist), 'My tasks'),
  overview(Icon(Icons.admin_panel_settings_outlined), 'Overview'),
  dashboard(Icon(Icons.dashboard_outlined), 'Dashboard', 'Flood conditions'),
  map(Icon(Icons.map_outlined), 'Live map'),
  alerts(Icon(Icons.notifications_outlined), 'Flood alerts'),
  roads(RoadIcon(), 'Road conditions');

  const AppPage(this.icon, this.label, [this._title]);
  final Widget icon;
  final String label;
  final String? _title;
  String get title => _title ?? label;

  /// The page this person lands on.
  static AppPage homeFor(Account? account) => switch (account?.role) {
    'staff' => tasks,
    'admin' => overview,
    _ => dashboard,
  };

  static List<AppPage> visibleTo(Account? account) => [
    for (final page in values)
      if ((page != tasks && page != overview) || page == homeFor(account)) page,
  ];
}

/// The app's menu. Slides in on phones and stays open beside the page on tablets.
class AppDrawer extends StatelessWidget {
  const AppDrawer({
    super.key,
    required this.page,
    required this.onSelect,
    required this.onWelcome,
    required this.onSignIn,
    required this.onSignOut,
  });
  final AppPage page;
  final ValueChanged<AppPage> onSelect;
  final VoidCallback onWelcome, onSignIn, onSignOut;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final account = store.account;
    final alerts = store.dashboard?.alerts.length ?? 0;
    Widget item(
      Widget icon,
      String label,
      VoidCallback onTap, {
      bool selected = false,
      Widget? trailing,
    }) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: ListTile(
        leading: icon,
        title: Text(label),
        trailing: trailing,
        selected: selected,
        selectedColor: navy,
        selectedTileColor: const Color(0xFFCDEBEE),
        iconColor: slate,
        textColor: const Color(0xFF1E293B),
        titleTextStyle: TextStyle(
          fontSize: 16,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        onTap: onTap,
      ),
    );
    return Drawer(
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(),
      child: ListView(
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        children: [
          Container(
            color: navy,
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.paddingOf(context).top + 22,
              20,
              20,
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Image.asset(
                    'assets/logo.png',
                    width: 58,
                    height: 58,
                    excludeFromSemantics: true,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        account?.name ?? 'AgooWatch',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        account?.roleLabel ?? 'Flood and road monitoring',
                        style: const TextStyle(color: Color(0xFFD5E4EC)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          for (final entry in AppPage.visibleTo(account))
            item(
              entry.icon,
              entry.label,
              () => onSelect(entry),
              selected: entry == page,
              trailing: entry == AppPage.alerts && alerts > 0
                  ? Badge(
                      label: Text('$alerts', semanticsLabel: '$alerts active'),
                      backgroundColor: const Color(0xFFB91C1C),
                    )
                  : null,
            ),
          const Divider(height: 24, indent: 24, endIndent: 24),
          item(
            const Icon(Icons.waving_hand_outlined),
            'Welcome page',
            onWelcome,
          ),
          if (account == null)
            item(const Icon(Icons.login), 'Staff sign in', onSignIn)
          else
            item(const Icon(Icons.logout), 'Sign out', onSignOut),
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: Text(
              'AgooWatch supports, and does not replace, official warnings. Follow instructions from local authorities.',
              style: TextStyle(fontSize: 13, height: 1.45, color: slate),
            ),
          ),
        ],
      ),
    );
  }
}
