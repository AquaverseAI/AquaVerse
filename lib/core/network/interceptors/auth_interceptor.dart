import '../session_refresh.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../storage/secure_token_storage.dart';

/// Handles authentication by attaching JWT tokens to every request
class AuthInterceptor extends QueuedInterceptor {
  final FlutterSecureStorage secureStorage;
  final SharedPreferences preferences;
  late final SecureTokenStorage _tokenStorage;
  final String? expectedAccountId;
  final bool authOnly;
  final SessionRefresh? refresh;

  AuthInterceptor({
    required this.secureStorage,
    required this.preferences,
    this.expectedAccountId,
    this.authOnly = false,
    this.refresh,
  }) {
    _tokenStorage = SecureTokenStorage(
      secureStorage: secureStorage,
      preferences: preferences,
    );
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // Skip auth for public endpoints
    if (_isPublicEndpoint(options.path)) {
      return handler.next(options);
    }

    try {
      var token = await _tokenStorage.getAccessToken();
      final account = SecureTokenStorage.accountIdFromToken(token);
      final scoped =
          account != null &&
          (authOnly
              ? options.path == '/v1/auth/me'
              : account == expectedAccountId);
      if (scoped && refresh != null) {
        token = await refresh!.tokenFor(account);
      }
      final allowed =
          scoped &&
          token != null &&
          !await _tokenStorage.isAccessTokenExpired() &&
          SecureTokenStorage.accountIdFromToken(token) == account;
      if (!allowed) {
        return handler.reject(
          DioException(
            requestOptions: options,
            type: DioExceptionType.cancel,
            message: 'No active session for this account',
          ),
        );
      }
      options.headers['Authorization'] = 'Bearer $token';
      return handler.next(options);
    } on DioException catch (error) {
      return handler.reject(
        DioException(
          requestOptions: options,
          type: error.type,
          response: error.response,
          message: "Session refresh unavailable",
        ),
      );
    } catch (_) {
      return handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.cancel,
          message: 'Session unavailable',
        ),
      );
    }
  }

  bool _isPublicEndpoint(String path) {
    final publicEndpoints = [
      '/v1/auth/otp/request',
      '/v1/auth/otp/verify',
      '/v1/auth/token',
      '/v1/health',
    ];
    return publicEndpoints.any((endpoint) => path == endpoint);
  }
}
