import 'package:flutter/foundation.dart';

enum AppEnvironment {
  development,
  demo,
  staging,
  production;

  /// A second lock besides the server's: other builds ignore a code in a reply.
  bool get showsDemoCode => this == development || this == demo;
}

/// Build-time configuration.
///
///     flutter run --dart-define=AQUA_ENV=demo --dart-define=API_BASE_URL=http://10.0.2.2:8000
///
/// The environment only chooses a server and how the build labels itself. Demo
/// sign-in codes are issued, or not, by the server.
abstract final class EnvironmentConfig {
  static const _name = String.fromEnvironment('AQUA_ENV');
  static const _baseUrl = String.fromEnvironment('API_BASE_URL');

  static final AppEnvironment current = _name.isEmpty
      ? (kReleaseMode ? AppEnvironment.production : AppEnvironment.development)
      : AppEnvironment.values.byName(_name);

  /// Off, as on the server: a reworded answer is only checked for invented
  /// numbers, not for changed units, negations or dropped safety advice.
  static const bool usesOnDeviceAi = bool.fromEnvironment('AQUA_ON_DEVICE_AI');

  static bool get isProduction => current == AppEnvironment.production;

  static final String apiBaseUrl = resolveBaseUrl(current, _baseUrl);

  @visibleForTesting
  static String resolveBaseUrl(AppEnvironment env, String override) {
    final url = override.isNotEmpty
        ? override
        : switch (env) {
            // The Android emulator's alias for the development machine.
            AppEnvironment.development || AppEnvironment.demo => 'http://10.0.2.2:8000',
            AppEnvironment.staging => 'https://staging-api.aquaverse.ai',
            AppEnvironment.production => 'https://api.aquaverse.ai',
          };
    final local = env == AppEnvironment.development || env == AppEnvironment.demo;
    if (!local && !url.startsWith('https://')) {
      throw StateError('${env.name} builds must use an https:// API_BASE_URL');
    }
    return url;
  }

  static const String appVersion = '1.0.0';
}
