import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/models.dart';

class StoredSession {
  const StoredSession({required this.accessToken, required this.refreshToken, this.profile});

  final String accessToken;
  final String refreshToken;
  final UserProfile? profile;
}

/// The signed-in session, in the Android Keystore-backed store.
///
/// Background sync runs in its own isolate, so this always reads through and
/// never caches a token that the other isolate may have replaced.
class SecureTokenStorage {
  const SecureTokenStorage(this._storage);

  static const _tokensKey = 'aquaverse_session_tokens';
  static const _profileKey = 'aquaverse_session_profile';

  final FlutterSecureStorage _storage;

  Future<StoredSession?> read() async {
    try {
      final raw = await _storage.read(key: _tokensKey);
      if (raw == null) return null;
      final tokens = jsonDecode(raw) as Map<String, dynamic>;
      final profile = await _storage.read(key: _profileKey);
      return StoredSession(
        accessToken: tokens['access'] as String,
        refreshToken: tokens['refresh'] as String,
        profile: profile == null
            ? null
            : UserProfile.fromJson(jsonDecode(profile) as Map<String, dynamic>),
      );
    } on PlatformException {
      // The keystore key is gone (for example after a device restore), so what
      // is stored can never be decrypted again.
      await clear();
      return null;
    }
  }

  /// One write, so the pair can never be half updated.
  Future<void> saveTokens(SessionTokens tokens) => _storage.write(
        key: _tokensKey,
        value: jsonEncode({'access': tokens.accessToken, 'refresh': tokens.refreshToken}),
      );

  Future<void> saveProfile(UserProfile profile) =>
      _storage.write(key: _profileKey, value: jsonEncode(profile));

  Future<void> clear() async {
    await _storage.delete(key: _tokensKey);
    await _storage.delete(key: _profileKey);
  }
}
