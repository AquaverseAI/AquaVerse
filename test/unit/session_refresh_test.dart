import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:aquaverse_farmer_app/core/network/session_refresh.dart';
import 'package:aquaverse_farmer_app/core/storage/secure_token_storage.dart';

const account = '11111111-1111-1111-1111-111111111111';
const other = '22222222-2222-2222-2222-222222222222';
String jwt(String sub, String suffix) =>
    'header.${base64Url.encode(utf8.encode(jsonEncode({'iss': 'aquaverse-backend', 'sub': sub})))}.$suffix';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<SecureTokenStorage> storage() async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    final value = SecureTokenStorage(
      secureStorage: const FlutterSecureStorage(),
      preferences: await SharedPreferences.getInstance(),
    );
    await value.saveTokens(
      accessToken: jwt(account, 'old'),
      refreshToken: 'old-secret',
      expiresInSeconds: 1,
      role: 'farmer',
    );
    return value;
  }

  test(
    'concurrent refresh only rotates once and logout revokes latest secret',
    () async {
      final s = await storage();
      final dio = Dio();
      var rotations = 0;
      var revoked = false;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (o, h) async {
            if (o.path.endsWith('/logout')) {
              expect(o.data['refresh_token'], 'new-secret');
              revoked = true;
              h.resolve(Response(requestOptions: o, statusCode: 204));
              return;
            }
            rotations++;
            await Future<void>.delayed(const Duration(milliseconds: 20));
            h.resolve(
              Response(
                requestOptions: o,
                statusCode: 200,
                data: {
                  'access_token': jwt(account, 'new'),
                  'refresh_token': 'new-secret',
                  'expires_in': 900,
                  'role': 'farmer',
                },
              ),
            );
          },
        ),
      );
      final refresh = SessionRefresh(s, dio);
      final tokens = await Future.wait(
        List.generate(5, (_) => refresh.tokenFor(account)),
      );
      expect(rotations, 1);
      expect(tokens.every((t) => t == jwt(account, 'new')), isTrue);
      await refresh.revoke();
      expect(revoked, isTrue);
      expect(await s.hasTokens(), isFalse);
    },
  );
  test(
    'reject response for a different account without overwriting storage',
    () async {
      final s = await storage();
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (o, h) => h.resolve(
            Response(
              requestOptions: o,
              statusCode: 200,
              data: {
                'access_token': jwt(other, 'new'),
                'refresh_token': 'other-secret',
                'expires_in': 900,
                'role': 'farmer',
              },
            ),
          ),
        ),
      );
      expect(await SessionRefresh(s, dio).tokenFor(account), isNull);
      expect(await s.getRefreshToken(), 'old-secret');
    },
  );
}
