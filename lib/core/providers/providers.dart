import 'dart:developer' as developer;
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../config/environment_config.dart';
import '../data/farm_store.dart';
import '../data/sent_photos.dart';
import '../database/database.dart';
import '../network/api_client.dart';
import '../network/interceptors/auth_interceptor.dart';
import '../network/interceptors/logging_interceptor.dart';
import '../session/session.dart';
import '../storage/onboarding_flag_store.dart';
import '../storage/secure_token_storage.dart';
import '../sync/sync_controller.dart';
import 'shared_preferences_provider.dart';

/// Records a problem that was handled but should not go unnoticed. Messages
/// must not contain codes, tokens, phone numbers or farm data.
typedef Report = void Function(String message, Object error);

final reportProvider = Provider<Report>(
  (_) => (message, error) => developer.log('$message (${error.runtimeType})', name: 'AquaVerse'),
);

final onboardingFlagsProvider = Provider<OnboardingFlagStore>(
  (ref) => OnboardingFlagStore(ref.watch(sharedPreferencesProvider)),
);

final secureStorageProvider = Provider<FlutterSecureStorage>((_) => const FlutterSecureStorage());

final tokenStorageProvider = Provider<SecureTokenStorage>(
  (ref) => SecureTokenStorage(ref.watch(secureStorageProvider)),
);

/// The FCM token of this phone, or null when push is not set up.
final pushTokenProvider = Provider<Future<String?> Function()>((_) => () async => null);

Dio createDio(SecureTokenStorage storage, {Future<void> Function()? onSessionEnded}) {
  final options = BaseOptions(
    baseUrl: EnvironmentConfig.apiBaseUrl,
    connectTimeout: const Duration(seconds: 15),
    sendTimeout: const Duration(seconds: 30),
    receiveTimeout: const Duration(seconds: 30),
    contentType: Headers.jsonContentType,
  );
  final dio = Dio(options);
  dio.interceptors.add(AuthInterceptor(
    storage: storage,
    plainDio: Dio(options),
    onSessionEnded: onSessionEnded,
  ));
  if (kDebugMode) dio.interceptors.add(LoggingInterceptor());
  return dio;
}

/// For pre-signed file uploads: no base URL and never an access token.
Dio createUploadDio() => Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(minutes: 2),
      receiveTimeout: const Duration(seconds: 30),
    ));

final dioProvider = Provider<Dio>((ref) => createDio(
      ref.watch(tokenStorageProvider),
      onSessionEnded: () => ref.read(sessionProvider.notifier).handleExpired(),
    ));

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient(ref.watch(dioProvider)));

/// The database of version 1.0.0, which every account on the phone shared.
final legacyDatabaseProvider = Provider<Future<File> Function()>(
  (_) => () async =>
      File(p.join((await getApplicationDocumentsDirectory()).path, 'aquaverse.sqlite')),
);

/// Entries in that file for ponds the signed-in account does not have.
final legacyEntriesLeftProvider = StateProvider<int>((_) => 0);

/// The signed-in user's own database.
final databaseProvider = Provider<AppDatabase>((ref) {
  final userId = ref.watch(sessionProvider.select((s) => s.isSignedIn ? s.user!.sub : null));
  if (userId == null) throw StateError('No farm data is available while signed out');
  final db = AppDatabase(userId);
  ref.onDispose(db.close);
  return db;
});

final farmStoreProvider = Provider<FarmStore>((ref) => FarmStore(
      ref.watch(databaseProvider),
      onQueued: () => ref.read(syncProvider.notifier).syncNow(),
    ));

final sentPhotosProvider = Provider<SentPhotos>((_) => const SentPhotos());
