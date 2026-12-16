import 'package:flutter/foundation.dart';

/// Environment configuration for the app
class EnvironmentConfig {
  static const bool isDevelopment =
      !kReleaseMode && bool.fromEnvironment('DEV', defaultValue: false);
  // Remote mock testing is debug-only and always uses a configured HTTPS origin.
  static const bool isRemoteTest =
      kDebugMode &&
      isDevelopment &&
      bool.fromEnvironment('REMOTE_TEST', defaultValue: false);
  // Dedicated public demo build: no real account or OTP UI.
  static const bool isDemoGuest =
      kDebugMode &&
      isDevelopment &&
      bool.fromEnvironment('DEMO_GUEST', defaultValue: false);
  static String? _testAccess;
  static bool setRemoteTestAccess(String value) {
    if (!isRemoteTest ||
        !RegExp(r'^(?:[a-f0-9]{64}|[A-Za-z0-9+/]{43}=)$').hasMatch(value)) {
      return false;
    }
    _testAccess = value;
    return true;
  }

  static String? get remoteTestAccess => isRemoteTest ? _testAccess : null;

  static const bool isStaging = bool.fromEnvironment(
    'STAGING',
    defaultValue: false,
  );
  static const String _envBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  // Deployment supplies API_BASE_URL; never guess a server address.
  static String get apiBaseUrl {
    final uri = Uri.tryParse(_envBaseUrl);
    if (uri == null ||
        !uri.hasAuthority ||
        (uri.scheme != 'https' &&
            !(isDevelopment &&
                !isRemoteTest &&
                !isDemoGuest &&
                uri.scheme == 'http')) ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.path.isNotEmpty && uri.path != '/') {
      throw StateError('Configure a valid API_BASE_URL at build time.');
    }
    return _envBaseUrl;
  }

  // App version
  static const String appVersion = '1.0.0';
  // Release CI must pass the same integer as --build-number.
  static const int buildNumber = int.fromEnvironment(
    'APP_BUILD_NUMBER',
    defaultValue: 1,
  );

  // Feature flags
  static const bool enableOfflineMode = true;
  static const bool enableLogging = kDebugMode;
}
