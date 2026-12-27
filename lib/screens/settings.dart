// lib/screens/settings.dart
//
// App settings for FloodNav. (Simplified)
// - Shows user profile data and allows updates.
// - Persists map settings with SharedPreferences.

import 'package:flood_nav/auths/auth-gate.dart';
import 'package:flood_nav/screens/update-profile.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flood_nav/widgets/responsive_app_shell.dart';

const kNavy = Color(0xFF0D1D50);

class SettingsPage extends StatefulWidget {
  static const routeName = '/settings';
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  // Changed to non-final to allow re-fetching after updates
  User? _currentUser = FirebaseAuth.instance.currentUser;
  late final TextEditingController _nameController;

  // Local state mirrors (load/save via SettingsRepo)
  bool _autoReroute = SettingsRepo.defaultAutoReroute;
  double _hazardRadius = SettingsRepo.defaultHazardRadiusM;

  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: _currentUser?.displayName ?? '',
    );
    _load();
  }

  Future<void> _load() async {
    _autoReroute = await SettingsRepo.getAutoReroute();
    _hazardRadius = await SettingsRepo.getHazardRadius();
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _reset() async {
    await SettingsRepo.reset();
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Settings reset to defaults')));
  }

  Future<void> _showUpdateProfileDialog() async {
    _nameController.text = _currentUser?.displayName ?? '';
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        // Use a StatefulBuilder to manage the state of the dialog locally
        return StatefulBuilder(
          builder: (context, setDialogState) {
            bool isSaveDisabled = _nameController.text.trim().isEmpty;
            _nameController.addListener(() {
              setDialogState(() {
                isSaveDisabled = _nameController.text.trim().isEmpty;
              });
            });

            return AlertDialog(
              title: const Text('Update Profile'),
              content: SingleChildScrollView(
                child: ListBody(
                  children: <Widget>[
                    TextFormField(
                      controller: _nameController,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Display Name',
                        hintText: 'Enter your name',
                        prefixIcon: Icon(Icons.person),
                      ),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  child: const Text('Cancel'),
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                ),
                FilledButton(
                  onPressed: isSaveDisabled
                      ? null // Disable button if name is empty
                      : () async {
                          await _currentUser?.updateDisplayName(
                            _nameController.text.trim(),
                          );
                          // Refresh user to get the latest data
                          await _currentUser?.reload();
                          // Re-assign the user instance to ensure it's the freshest copy
                          _currentUser = FirebaseAuth.instance.currentUser;

                          // Update the main screen's UI
                          setState(() {});

                          if (mounted) {
                            Navigator.of(context).pop();
                            _toast('Profile updated successfully');
                          }
                        },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: const TextScaler.linear(0.94)),
      child: ResponsiveAppShell(
        title: 'Settings',
        subtitle: 'Manage your profile and route-safety preferences',
        currentRoute: '/settings',
        maxContentWidth: 1040,
        actions: [
          IconButton(
            tooltip: 'Reset to defaults',
            onPressed: _loading ? null : _reset,
            icon: const Icon(Icons.restore_rounded),
          ),
        ],
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : LayoutBuilder(
                builder: (context, constraints) {
                  final account = _Section(
                    title: 'Account',
                    children: [
                      ListTile(
                        leading: const Icon(Icons.email_outlined),
                        title: const Text('Email'),
                        subtitle: Text(_currentUser?.email ?? 'Not signed in'),
                      ),
                      ListTile(
                        leading: const Icon(Icons.badge_outlined),
                        title: const Text('Display Name'),
                        subtitle: Text(
                          _currentUser?.displayName?.isNotEmpty == true
                              ? _currentUser!.displayName!
                              : 'Not set',
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.edit_outlined),
                        title: const Text('Update Profile'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const UpdateProfilePage(),
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          Icons.logout_rounded,
                          color: Colors.red.shade700,
                        ),
                        title: Text(
                          'Sign out',
                          style: TextStyle(color: Colors.red.shade700),
                        ),
                        onTap: _signOut,
                      ),
                    ],
                  );
                  final map = _Section(
                    title: 'Map Settings',
                    children: [
                      SwitchListTile(
                        value: _autoReroute,
                        onChanged: (v) async {
                          setState(() => _autoReroute = v);
                          await SettingsRepo.setAutoReroute(v);
                          _toast('Auto-reroute ${v ? "enabled" : "disabled"}');
                        },
                        title: const Text('Auto-reroute on hazard'),
                        subtitle: const Text(
                          'Automatically find a new path if your route is blocked.',
                        ),
                      ),
                      ListTile(
                        title: const Text('Hazard avoidance radius'),
                        subtitle: Text('${_hazardRadius.toStringAsFixed(0)} m'),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Slider(
                          value: _hazardRadius,
                          min: 100,
                          max: 300,
                          divisions: 20,
                          label: '${_hazardRadius.round()} m',
                          onChanged: (v) => setState(() => _hazardRadius = v),
                          onChangeEnd: (v) async {
                            await SettingsRepo.setHazardRadius(v);
                            _toast('Hazard radius set to ${v.round()} m');
                          },
                        ),
                      ),
                    ],
                  );
                  if (constraints.maxWidth >= 760) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: account),
                        const SizedBox(width: 18),
                        Expanded(child: map),
                      ],
                    );
                  }
                  return Column(
                    children: [account, const SizedBox(height: 16), map],
                  );
                },
              ),
      ),
    );
  }

  Future<void> _signOut() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const AuthGate()),
      (_) => false,
    );
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }
}

/* ---------- Section wrapper ---------- */

class _Section extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Section({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      margin: EdgeInsets.zero,
      shadowColor: Colors.black.withOpacity(0.1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              title.toUpperCase(),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

/* ---------- Settings repository (SharedPreferences) ---------- */

class SettingsRepo {
  // keys
  static const _kAutoReroute = 'settings.autoReroute';
  static const _kHazardRadius = 'settings.hazardRadius';

  // defaults
  static const bool defaultAutoReroute = false; // manual by default
  static const double defaultHazardRadiusM = 180.0;

  static Future<SharedPreferences> _p() => SharedPreferences.getInstance();

  static Future<bool> getAutoReroute() async =>
      (await _p()).getBool(_kAutoReroute) ?? defaultAutoReroute;
  static Future<void> setAutoReroute(bool v) async =>
      (await _p()).setBool(_kAutoReroute, v);

  static Future<double> getHazardRadius() async =>
      (await _p()).getDouble(_kHazardRadius) ?? defaultHazardRadiusM;
  static Future<void> setHazardRadius(double v) async =>
      (await _p()).setDouble(_kHazardRadius, v);

  static Future<void> reset() async {
    final p = await _p();
    await Future.wait([
      p.setBool(_kAutoReroute, defaultAutoReroute),
      p.setDouble(_kHazardRadius, defaultHazardRadiusM),
    ]);
  }
}
