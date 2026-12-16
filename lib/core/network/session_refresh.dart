import 'package:dio/dio.dart';
import '../storage/secure_token_storage.dart';
import '../models/models.dart';

/// Shared across scoped API clients. A single refresh operation rotates the
/// secret once. An account switch must never save another account's response.
class SessionRefresh {
  final SecureTokenStorage storage;
  final Dio transport;
  Future<String?>? _inFlight;
  String? _inFlightAccount;
  bool _closing = false;
  SessionRefresh(this.storage, this.transport);

  Future<String?> tokenFor(String account, {bool force = false}) async {
    if (_closing) return null;
    final token = await storage.getAccessToken();
    if (SecureTokenStorage.accountIdFromToken(token) != account) return null;
    final expired = await storage.isAccessTokenExpired();
    if (!force &&
        !await storage.isAccessTokenExpired(
          margin: const Duration(seconds: 60),
        )) {
      return token;
    }
    final secret = await storage.getRefreshToken();
    if (secret == null || secret.isEmpty) {
      return expired || force ? null : token;
    }
    if (_inFlight != null) {
      if (_inFlightAccount != account) return null;
      return _inFlight!;
    }
    _inFlightAccount = account;
    final task = _rotate(account, secret, token, allowOld: !expired && !force);
    _inFlight = task;
    try {
      return await task;
    } finally {
      if (identical(_inFlight, task)) {
        _inFlight = null;
        _inFlightAccount = null;
      }
    }
  }

  Future<String?> _rotate(
    String account,
    String secret,
    String? oldToken, {
    required bool allowOld,
  }) async {
    try {
      final res = await transport.post<Map<String, dynamic>>(
        '/v1/auth/token',
        data: {'grant_type': 'refresh_token', 'refresh_token': secret},
      );
      final updated = AuthTokenResponse.fromJson(res.data!);
      if (SecureTokenStorage.accountIdFromToken(updated.accessToken) !=
              account ||
          updated.refreshToken == null ||
          updated.refreshToken!.isEmpty ||
          await storage.getRefreshToken() != secret) {
        return null;
      }
      await storage.saveTokens(
        accessToken: updated.accessToken,
        refreshToken: updated.refreshToken!,
        expiresInSeconds: updated.expiresIn,
        role: updated.role == 'staff' ? 'officer' : updated.role,
      );
      return updated.accessToken;
    } on DioException catch (error) {
      // A confirmed denial invalidates this session; transport failure does not
      // destroy a still-valid token or local queued records.
      if ([401, 403].contains(error.response?.statusCode)) {
        if (await storage.getRefreshToken() == secret) {
          await storage.clearTokens();
        }
        return null;
      }
      if (allowOld && await storage.getRefreshToken() == secret) {
        return oldToken;
      }
      rethrow;
    }
  }

  Future<void> revoke() async {
    _closing = true;
    try {
      try {
        await _inFlight;
      } catch (_) {}
      final secret = await storage.getRefreshToken();
      if (secret != null && secret.isNotEmpty) {
        await transport.post(
          '/v1/auth/logout',
          data: {'refresh_token': secret},
        );
      }
    } finally {
      await storage.clearTokens();
      _closing = false;
    }
  }
}
