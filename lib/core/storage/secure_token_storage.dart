import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Handles secure storage of authentication tokens
class SecureTokenStorage {
  static const String _accessTokenKey = 'aquaverse_access_token';
  static const String _refreshTokenKey = 'aquaverse_refresh_token';
  static const String _tokenExpireTimeKey = 'aquaverse_token_expire_time';
  static const String _userRoleKey = 'aquaverse_user_role';

  final FlutterSecureStorage secureStorage;
  final SharedPreferences preferences;

  SecureTokenStorage({required this.secureStorage, required this.preferences});

  /// Save access and refresh tokens
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
    int? expiresInSeconds,
    String? role,
  }) async {
    await secureStorage.write(key: _accessTokenKey, value: accessToken);
    await secureStorage.write(key: 'auth_token', value: accessToken);
    await secureStorage.write(key: _refreshTokenKey, value: refreshToken);

    if (role != null) {
      await secureStorage.write(key: _userRoleKey, value: role);
    }

    // Store expiration time if provided
    if (expiresInSeconds != null) {
      final expirationTime = DateTime.now()
          .add(Duration(seconds: expiresInSeconds))
          .millisecondsSinceEpoch;
      await secureStorage.write(
        key: _tokenExpireTimeKey,
        value: expirationTime.toString(),
      );
      await preferences.remove(_tokenExpireTimeKey);
    }
  }

  /// Get the access token
  Future<String?> getAccessToken() async {
    final token = await secureStorage.read(key: _accessTokenKey);
    if (token != null && token.isNotEmpty) return token;
    return await secureStorage.read(key: 'auth_token');
  }

  /// Select a local account namespace from a server-issued token.
  /// This does not verify the JWT; the API remains the authentication authority.
  static String? accountIdFromToken(String? token) {
    try {
      final parts = token!.split('.');
      if (parts.length != 3) return null;
      final claims =
          jsonDecode(
                utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
              )
              as Map<String, dynamic>;
      final sub = claims['sub'];
      if (claims['iss'] != 'aquaverse-backend' ||
          sub is! String ||
          !RegExp(
            r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
          ).hasMatch(sub)) {
        return null;
      }
      return sub.toLowerCase();
    } catch (_) {
      return null;
    }
  }

  Future<String?> getActiveAccountId() async {
    if (await isAccessTokenExpired()) return null;
    return accountIdFromToken(await getAccessToken());
  }

  /// Get the refresh token
  Future<String?> getRefreshToken() async {
    return await secureStorage.read(key: _refreshTokenKey);
  }

  /// Get the verified user role
  Future<String?> getUserRole() async {
    return await secureStorage.read(key: _userRoleKey);
  }

  /// Check if access token is expired
  Future<bool> isAccessTokenExpired({Duration margin = Duration.zero}) async {
    final stored = await secureStorage.read(key: _tokenExpireTimeKey);
    final expirationTime =
        int.tryParse(stored ?? '') ?? preferences.getInt(_tokenExpireTimeKey);
    if (expirationTime == null) {
      return true; // Missing expiry must not authorize offline access
    }
    return DateTime.now().add(margin).millisecondsSinceEpoch >= expirationTime;
  }

  /// Clear all tokens
  Future<void> clearTokens() async {
    await secureStorage.delete(key: _accessTokenKey);
    await secureStorage.delete(key: _refreshTokenKey);
    await secureStorage.delete(key: 'auth_token');
    await secureStorage.delete(key: _userRoleKey);
    await secureStorage.delete(key: _tokenExpireTimeKey);
    await preferences.remove(_tokenExpireTimeKey);
  }

  /// Check if any token is stored
  Future<bool> hasTokens() async {
    final accessToken = await getAccessToken();
    return accessToken != null && accessToken.isNotEmpty;
  }
}
