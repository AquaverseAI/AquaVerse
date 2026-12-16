import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/models.dart';
import '../config/environment_config.dart';
import '../providers/providers.dart';
import '../storage/secure_token_storage.dart';
import 'api_client.dart';
import 'session_refresh.dart';
import '../notifications/android_notifications.dart';

class AuthResponse {
  final bool success;
  final String message;
  final String? token;
  final String? role;
  final String? requestId;
  final String? devOtp;

  AuthResponse({
    required this.success,
    required this.message,
    this.token,
    this.role,
    this.requestId,
    this.devOtp,
  });
}

/// Authentication API Service handling OTP request, verification, session check and logout.
class AuthApiService {
  final ApiClient _api;
  final SecureTokenStorage _tokenStorage;
  String? _lastRequestId;
  String _mobileRole(String role) => role == 'staff' ? 'officer' : role;

  final void Function(String?)? onSessionChanged;
  final Future<void> Function()? beforeLogout;
  final SessionRefresh? sessionRefresh;
  AuthApiService(
    this._api,
    this._tokenStorage, {
    this.onSessionChanged,
    this.beforeLogout,
    this.sessionRefresh,
  });

  /// Calls `/v1/auth/otp/request` endpoint for 10-digit mobile number
  Future<AuthResponse> requestOtp(String mobileNumber) async {
    final cleanMobile = mobileNumber.replaceAll(RegExp(r'\D'), '');

    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(cleanMobile)) {
      return AuthResponse(
        success: false,
        message: 'Please enter a valid 10-digit mobile number',
      );
    }

    final formattedPhone = '+91$cleanMobile';
    _lastRequestId = null;

    try {
      final response = await _api.requestOtp({'phone': formattedPhone});

      _lastRequestId = response.requestId;
      return AuthResponse(
        success: true,
        message: response.message,
        requestId: _lastRequestId,
        devOtp: EnvironmentConfig.isDevelopment ? response.devOtp : null,
      );
    } on DioException catch (e) {
      final detail = e.response?.data is Map
          ? (e.response!.data['detail'] ?? e.response!.data['message'])
          : null;
      return AuthResponse(
        success: false,
        message: detail?.toString() ?? e.message ?? 'Failed to send OTP',
      );
    } catch (_) {
      return AuthResponse(
        success: false,
        message: 'Network error. Please check connection.',
      );
    }
  }

  /// Calls `/v1/auth/otp/verify` endpoint for 6-digit OTP code
  Future<AuthResponse> verifyOtp(
    String mobileNumber,
    String otpCode, {
    String? role,
  }) async {
    final cleanMobile = mobileNumber.replaceAll(RegExp(r'\D'), '');
    final cleanOtp = otpCode.trim();

    if (!RegExp(r'^\d{6}$').hasMatch(cleanOtp) || cleanMobile.length != 10) {
      return AuthResponse(
        success: false,
        message: 'Please enter a valid 6-digit OTP code',
      );
    }

    if (_lastRequestId == null || _lastRequestId!.isEmpty) {
      return AuthResponse(success: false, message: 'Request a new OTP first.');
    }
    final formattedPhone = '+91$cleanMobile';
    final payload = <String, dynamic>{
      'request_id': _lastRequestId ?? '',
      'phone': formattedPhone,
      'otp': cleanOtp,
    };

    try {
      final response = await _api.verifyOtp(payload);
      _lastRequestId = null;

      final account = SecureTokenStorage.accountIdFromToken(
        response.accessToken,
      );
      if (account == null) {
        return AuthResponse(
          success: false,
          message: 'Invalid account identity',
        );
      }
      // Save tokens & verified role securely in flutter_secure_storage
      await _tokenStorage.saveTokens(
        accessToken: response.accessToken,
        refreshToken: response.refreshToken ?? '',
        expiresInSeconds: response.expiresIn,
        role: _mobileRole(response.role),
      );

      onSessionChanged?.call(account);
      return AuthResponse(
        success: true,
        message: 'OTP verified successfully',
        token: response.accessToken,
        role: _mobileRole(response.role),
      );
    } on DioException catch (e) {
      final detail = e.response?.data is Map
          ? (e.response!.data['detail'] ?? e.response!.data['message'])
          : null;
      return AuthResponse(
        success: false,
        message: detail?.toString() ?? 'Invalid OTP code',
      );
    } catch (_) {
      return AuthResponse(
        success: false,
        message: 'Verification failed. Please check connection.',
      );
    }
  }

  /// Calls `GET /v1/auth/me` to validate session and fetch user identity
  Future<User?> getMe() async {
    final hasToken = await _tokenStorage.hasTokens();
    if (!hasToken) return null;

    try {
      return await _api.getMe();
    } catch (_) {
      return null;
    }
  }

  /// Attempts to refresh the authentication token and validates session via GET /v1/auth/me
  Future<AuthResponse> refreshToken() async {
    final hasToken = await _tokenStorage.hasTokens();
    if (!hasToken) {
      return AuthResponse(success: false, message: 'No active session token');
    }

    try {
      final user = await _api.getMe().timeout(const Duration(seconds: 4));
      final account = await _tokenStorage.getActiveAccountId();
      if (account == null || user.id.toLowerCase() != account) {
        await logout();
        return AuthResponse(success: false, message: 'Invalid account session');
      }
      onSessionChanged?.call(account);
      return AuthResponse(
        success: true,
        message: 'Session verified',
        token: await _tokenStorage.getAccessToken(),
        role: _mobileRole(user.role),
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 || e.response?.statusCode == 403) {
        await logout();
        return AuthResponse(
          success: false,
          message: 'Session expired or denied. Please log in again.',
        );
      }
      if (e.response == null && e.type != DioExceptionType.cancel) {
        return _offlineSession();
      }
      return AuthResponse(
        success: false,
        message: 'Session verification failed',
      );
    } on TimeoutException {
      return _offlineSession();
    } catch (_) {
      return AuthResponse(
        success: false,
        message: 'Session verification failed',
      );
    }
  }

  Future<AuthResponse> _offlineSession() async {
    final token = await _tokenStorage.getAccessToken();
    final role = await _tokenStorage.getUserRole();
    if (token != null &&
        token.isNotEmpty &&
        role == 'farmer' &&
        await _tokenStorage.getActiveAccountId() != null &&
        !await _tokenStorage.isAccessTokenExpired()) {
      return AuthResponse(
        success: true,
        message: 'Offline session valid',
        token: token,
        role: role,
      );
    }
    return AuthResponse(success: false, message: 'No valid offline session');
  }

  /// Clears stored token on Sign Out
  Future<void> logout() async {
    _lastRequestId = null;
    try {
      await beforeLogout?.call().timeout(const Duration(seconds: 4));
    } catch (_) {}
    try {
      await sessionRefresh?.revoke();
    } catch (_) {}
    await _tokenStorage.clearTokens();
    onSessionChanged?.call(null);
  }
}

final authApiServiceProvider = Provider<AuthApiService>((ref) {
  final api = ref.watch(authSessionApiProvider);
  final tokenStorage = ref.watch(tokenStorageProvider);
  final scope = ref.read(accountScopeProvider.notifier);
  return AuthApiService(
    api,
    tokenStorage,
    onSessionChanged: (id) => scope.state = id,
    sessionRefresh: ref.read(sessionRefreshProvider),
    beforeLogout: () =>
        ref.read(androidNotificationsProvider).revoke(ref.read(dioProvider)),
  );
});
