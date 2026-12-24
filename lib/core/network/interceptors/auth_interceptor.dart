import 'dart:async';

import 'package:dio/dio.dart';

import '../../models/models.dart';
import '../../storage/secure_token_storage.dart';

/// Adds the access token, and on a 401 refreshes once and repeats the request.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({required this.storage, required this.plainDio, this.onSessionEnded});

  static const _retried = 'auth_retried';
  static const _publicPaths = {
    '/v1/auth/otp/request',
    '/v1/auth/otp/verify',
    '/v1/auth/token/refresh',
    '/v1/auth/logout',
  };

  final SecureTokenStorage storage;

  /// Same base URL, no interceptors: used for the refresh and the repeat.
  final Dio plainDio;

  /// Called only when the server says the session is over.
  final Future<void> Function()? onSessionEnded;

  Future<String?>? _refreshing;

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (!_publicPaths.contains(options.path)) {
      final session = await storage.read();
      if (session != null) options.headers['Authorization'] = 'Bearer ${session.accessToken}';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final request = err.requestOptions;
    if (err.response?.statusCode != 401 ||
        _publicPaths.contains(request.path) ||
        request.extra[_retried] == true) {
      return handler.next(err);
    }
    try {
      final token = await _freshToken(request.headers['Authorization'] as String?);
      if (token == null) return handler.next(err);
      request.headers['Authorization'] = 'Bearer $token';
      request.extra[_retried] = true;
      handler.resolve(await plainDio.fetch<dynamic>(request));
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  /// A token newer than the one that failed, or null if the session is over.
  /// Throws when the refresh could not be attempted, e.g. offline.
  Future<String?> _freshToken(String? failedHeader) async {
    final session = await storage.read();
    if (session == null) return null;
    if ('Bearer ${session.accessToken}' != failedHeader) return session.accessToken;
    return _refreshing ??= _refresh(session.refreshToken).whenComplete(() => _refreshing = null);
  }

  Future<String?> _refresh(String refreshToken) async {
    try {
      final res = await plainDio.post<Map<String, dynamic>>(
        '/v1/auth/token/refresh',
        data: {'refresh_token': refreshToken},
      );
      final tokens = SessionTokens.fromJson(res.data!);
      await storage.saveTokens(tokens);
      return tokens.accessToken;
    } on DioException catch (e) {
      if (e.response?.statusCode != 401) rethrow;
      // Another isolate may have refreshed with the same token first.
      final current = await storage.read();
      if (current != null && current.refreshToken != refreshToken) return current.accessToken;
      await onSessionEnded?.call();
      return null;
    }
  }
}
