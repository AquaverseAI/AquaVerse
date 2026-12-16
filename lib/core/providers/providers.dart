import '../network/session_refresh.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config/environment_config.dart';
import '../database/database.dart';
import '../network/api_client.dart';
import '../network/interceptors/auth_interceptor.dart';
import '../network/interceptors/error_interceptor.dart';
import '../network/interceptors/remote_test_interceptor.dart';
import '../network/interceptors/logging_interceptor.dart';
import '../storage/secure_token_storage.dart';
import 'shared_preferences_provider.dart';

final accountScopeProvider = StateProvider<String?>((ref) => null);

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase(accountId: ref.watch(accountScopeProvider));
  ref.onDispose(() {
    db.close();
  });
  return db;
});

final secureStorageProvider = Provider<FlutterSecureStorage>((ref) {
  return const FlutterSecureStorage();
});

final tokenStorageProvider = Provider<SecureTokenStorage>((ref) {
  final secureStorage = ref.watch(secureStorageProvider);
  final prefs = ref.watch(sharedPreferencesProvider);
  return SecureTokenStorage(secureStorage: secureStorage, preferences: prefs);
});

final sessionRefreshProvider = Provider<SessionRefresh>((ref) {
  final transport = Dio(
    BaseOptions(
      baseUrl: EnvironmentConfig.apiBaseUrl,
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: Duration(seconds: EnvironmentConfig.isDemoGuest ? 60 : 8),
      sendTimeout: const Duration(seconds: 8),
      followRedirects: false,
    ),
  );
  attachRemoteTestAccess(transport);
  ref.onDispose(() => transport.close(force: true));
  return SessionRefresh(ref.watch(tokenStorageProvider), transport);
});

Dio _createDio(Ref ref, {String? accountId, bool authOnly = false}) {
  final secureStorage = ref.watch(secureStorageProvider);
  final preferences = ref.watch(sharedPreferencesProvider);
  final baseUrl = EnvironmentConfig.apiBaseUrl;

  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      sendTimeout: const Duration(seconds: 20),
      receiveTimeout: Duration(
        seconds: EnvironmentConfig.isDemoGuest ? 60 : 30,
      ),
      contentType: 'application/json',
      followRedirects: false,
    ),
  );

  attachRemoteTestAccess(dio);
  dio.interceptors.add(
    AuthInterceptor(
      secureStorage: secureStorage,
      preferences: preferences,
      expectedAccountId: accountId,
      authOnly: authOnly,
      refresh: ref.watch(sessionRefreshProvider),
    ),
  );

  if (EnvironmentConfig.isDevelopment) {
    dio.interceptors.add(LoggingInterceptor());
  }

  dio.interceptors.add(ErrorInterceptor());

  ref.onDispose(() => dio.close(force: true));
  return dio;
}

final dioProvider = Provider<Dio>(
  (ref) => _createDio(ref, accountId: ref.watch(accountScopeProvider)),
);

// Authentication uses a stable client, not a data client tied to a previous account.
final authSessionApiProvider = Provider<ApiClient>((ref) {
  final dio = _createDio(ref, authOnly: true);
  return ApiClient(dio, baseUrl: dio.options.baseUrl);
});

/// Master API Client Provider.
/// Connected directly to the AquaVerse FastAPI backend via Dio & Retrofit.
final apiClientProvider = Provider<ApiClient>((ref) {
  final dio = ref.watch(dioProvider);
  return ApiClient(dio, baseUrl: dio.options.baseUrl);
});
