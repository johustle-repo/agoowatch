import 'package:flutter/foundation.dart';

abstract final class AppConfig {
  /// Set with --dart-define=API_BASE_URL=https://your-domain/api/v1
  static const _configured = String.fromEnvironment('API_BASE_URL');

  /// 10.0.2.2 is the development computer as seen from the Android emulator.
  static const apiBaseUrl = _configured != ''
      ? _configured
      : 'http://10.0.2.2:8000/api/v1';

  static const pollInterval = Duration(seconds: 30);
  static const requestTimeout = Duration(seconds: 12);

  /// Saved data older than this can no longer be used to call anything safe.
  static const trustSavedDataFor = Duration(minutes: 60);

  static String? get problem =>
      kReleaseMode && !_configured.startsWith('https://')
      ? 'This build has no secure server address. Rebuild it with API_BASE_URL set to an https address.'
      : null;
}
