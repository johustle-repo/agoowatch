import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'data/app_store.dart';
import 'screens/alerts_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/login_screen.dart';
import 'screens/map_screen.dart';
import 'screens/road_screens.dart';
import 'screens/role_homes.dart';
import 'screens/welcome_screen.dart';
import 'widgets/app_drawer.dart';
import 'widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final welcomed = await _welcomed();
  final store = AppStore();
  if (AppConfig.problem == null) store.start();
  runApp(AgooWatchApp(store: store, showWelcome: !welcomed));
}

Future<bool> _welcomed() async {
  try {
    return (await SharedPreferences.getInstance()).getBool('welcomed') ?? false;
  } catch (_) {
    return true; // A storage problem must not delay flood information.
  }
}

class AgooWatchApp extends StatelessWidget {
  const AgooWatchApp({
    super.key,
    required this.store,
    this.showWelcome = false,
  });
  final AppStore store;
  final bool showWelcome;

  static Future<void> _enter(BuildContext context) async {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const HomeShell()),
    );
    try {
      await (await SharedPreferences.getInstance()).setBool('welcomed', true);
    } catch (_) {
      // The welcome page simply appears again next time.
    }
  }

  @override
  Widget build(BuildContext context) => StoreScope(
    store: store,
    child: MaterialApp(
      title: 'AgooWatch',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: teal,
          primary: navy,
          secondary: brand,
        ),
        scaffoldBackgroundColor: mist,
        appBarTheme: const AppBarTheme(
          backgroundColor: navy,
          foregroundColor: Colors.white,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          margin: const EdgeInsets.symmetric(vertical: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 50)),
        ),
      ),
      home: AppConfig.problem == null
          ? (showWelcome
                ? const WelcomeScreen(onContinue: _enter)
                : const HomeShell())
          : const Scaffold(
              body: Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'This build has no secure server address. Rebuild it with API_BASE_URL set to an https address.',
                  ),
                ),
              ),
            ),
    ),
  );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _scaffold = GlobalKey<ScaffoldState>();

  /// Null means this person's own home page, which follows their role.
  AppPage? _page;
  bool _menuOpen = false;

  void _closeMenu() => _scaffold.currentState?.closeDrawer();

  void _select(AppPage page) {
    _closeMenu();
    final home = AppPage.homeFor(StoreScope.of(context).account);
    setState(() => _page = page == home ? null : page);
  }

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
  );

  Future<void> _signIn() async {
    final store = StoreScope.of(context);
    _closeMenu();
    if (await openLogin(context) && mounted) {
      setState(() => _page = null);
      _say('Signed in as ${store.account?.name}.');
    }
  }

  Future<void> _signOut() async {
    final store = StoreScope.of(context);
    _closeMenu();
    await store.logout();
    if (!mounted) return;
    setState(() => _page = null);
    _say('Signed out.');
  }

  void _welcome() {
    _closeMenu();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const WelcomeScreen(onContinue: Navigator.pop),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Tablets have room to keep the menu open.
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final page = _page ?? AppPage.homeFor(StoreScope.of(context).account);
    final menu = AppDrawer(
      page: page,
      onSelect: _select,
      onWelcome: _welcome,
      onSignIn: _signIn,
      onSignOut: _signOut,
    );
    final body = Scaffold(
      key: _scaffold,
      drawer: wide ? null : menu,
      onDrawerChanged: (open) => setState(() => _menuOpen = open),
      appBar: AppBar(
        title: Text(
          page.title,
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: StoreScope.of(context).refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          const UpdateBar(),
          Expanded(
            child: switch (page) {
              AppPage.tasks => const StaffHome(),
              AppPage.overview => const AdminHome(),
              AppPage.dashboard => const DashboardScreen(),
              AppPage.map => const MapScreen(),
              AppPage.alerts => const AlertsScreen(),
              AppPage.roads => const RoadsScreen(),
            },
          ),
        ],
      ),
    );
    return PopScope(
      // Back closes the menu, then returns to the home page, then leaves the app.
      // Android must be told about the open menu, or it closes the whole app.
      canPop: _page == null && !_menuOpen,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        _menuOpen ? _closeMenu() : setState(() => _page = null);
      },
      child: wide
          ? Row(
              children: [
                SizedBox(width: 300, child: menu),
                Expanded(child: body),
              ],
            )
          : body,
    );
  }
}
