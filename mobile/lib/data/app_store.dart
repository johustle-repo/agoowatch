import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import 'api_client.dart';
import 'models.dart';

abstract interface class TokenStorage {
  Future<String?> read();
  Future<void> write(String? token);
}

class SecureTokenStorage implements TokenStorage {
  static const _storage = FlutterSecureStorage();
  @override
  Future<String?> read() => _storage.read(key: 'api_token');
  @override
  Future<void> write(String? token) => token == null
      ? _storage.delete(key: 'api_token')
      : _storage.write(key: 'api_token', value: token);
}

/// Shared app state: latest data, connection state and the signed-in account.
class AppStore extends ChangeNotifier with WidgetsBindingObserver {
  AppStore({ApiClient? api, TokenStorage? tokens, DateTime Function()? clock})
    : api = api ?? ApiClient(),
      _tokens = tokens ?? SecureTokenStorage(),
      _clock = clock ?? DateTime.now;

  final ApiClient api;
  final TokenStorage _tokens;
  final DateTime Function() _clock;
  Timer? _timer;
  bool _loading = false, _disposed = false;

  Dashboard? dashboard;
  DateTime? updatedAt;
  String? error;
  Account? account;

  /// True when what we hold is too old to describe anything as safe.
  bool get isOutdated =>
      updatedAt == null ||
      _clock().difference(updatedAt!) > AppConfig.trustSavedDataFor;

  Status shown(Status status) =>
      isOutdated && status.isSafe ? Status.unknown : status;

  Future<void> start() async {
    WidgetsBinding.instance.addObserver(this);
    await _loadSaved();
    _startPolling();
    await Future.wait([refresh(), _restoreAccount()]);
  }

  void _startPolling() {
    _timer?.cancel();
    _timer = Timer.periodic(AppConfig.pollInterval, (_) => refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPolling();
      refresh();
    } else if (state == AppLifecycleState.paused) {
      _timer?.cancel();
    }
  }

  Future<void> refresh() async {
    if (_loading) return;
    _loading = true;
    try {
      final json = await api.get('dashboard');
      dashboard = Dashboard.fromJson(json['data']);
      updatedAt = _clock();
      error = null;
      await _save(json['data']);
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'The server sent data this app cannot read.';
    } finally {
      _loading = false;
      _notify();
    }
  }

  Future<void> _save(Object data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'dashboard',
        jsonEncode({'at': updatedAt!.toUtc().toIso8601String(), 'data': data}),
      );
    } catch (_) {
      // Saving is only for offline use; fresh data is already on screen.
    }
  }

  Future<void> _loadSaved() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('dashboard');
      if (saved == null) return;
      final json = jsonDecode(saved);
      final data = Dashboard.fromJson(json['data']);
      updatedAt = DateTime.parse(json['at']);
      dashboard = data;
      _notify();
    } catch (_) {
      dashboard = null;
      updatedAt = null;
    }
  }

  Future<void> _restoreAccount() async {
    try {
      api.token = await _tokens.read();
      if (api.token == null) return;
      account = Account.fromJson((await api.get('auth/me'))['data']);
    } on ApiException catch (e) {
      // Only forget the login when the server rejects it, not when offline.
      if (e.status == 401 || e.status == 403) await _forget();
    } catch (_) {
      api.token = null;
    }
    _notify();
  }

  Future<void> login(String email, String password) async {
    final json = await api.post('auth/login', {
      'email': email,
      'password': password,
      'device_name': 'AgooWatch mobile app',
    });
    final token = json['data']['token'] as String;
    await _tokens.write(token);
    api.token = token;
    account = Account.fromJson(json['data']['user']);
    _notify();
  }

  Future<void> logout() async {
    try {
      await api.post('auth/logout');
    } on ApiException {
      // Signing out on this phone must work without a connection.
    }
    await _forget();
    _notify();
  }

  Future<void> _forget() async {
    api.token = null;
    account = null;
    await _tokens.write(null);
  }

  /// Runs a request that needs an account, and signs out if the server ended it.
  Future<T> _asUser<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on ApiException catch (e) {
      if (e.status == 401) {
        await _forget();
        _notify();
      }
      rethrow;
    }
  }

  Future<void> reportRoad(int roadId, String condition, String note) async {
    await _asUser(
      () => api.post('roads/$roadId/reports', {
        'condition': condition,
        if (note.isNotEmpty) 'note': note,
      }),
    );
    await refresh();
  }

  Future<List<RoadReport>> myReports() async {
    final json = await _asUser(() => api.get('my/reports'));
    return [for (final r in json['data']) RoadReport.fromJson(r)];
  }

  Future<AdminOverview> overview() async => AdminOverview.fromJson(
    (await _asUser(() => api.get('admin/overview')))['data'],
  );

  Future<void> publishAlert(String level, String title, String message) async {
    await _asUser(
      () => api.post('alerts', {
        'level': level,
        'title': title,
        'message': message,
      }),
    );
    await refresh();
  }

  Future<void> resolveAlert(int id) async {
    await _asUser(() => api.post('alerts/$id/resolve'));
    await refresh();
  }

  Future<RoadDetail> road(int id) async =>
      RoadDetail.fromJson((await api.get('roads/$id'))['data']);

  Future<({List<FloodAlert> items, bool more})> alerts(
    int page, {
    String? status,
  }) async {
    final filter = status == null ? '' : '&status=$status';
    final json = await api.get('alerts?page=$page$filter');
    return (
      items: [for (final a in json['data']) FloodAlert.fromJson(a)],
      more: (json['meta']['current_page'] as int) < json['meta']['last_page'],
    );
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child})
    : super(notifier: store);
  static AppStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
