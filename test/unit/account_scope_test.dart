import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:aquaverse_farmer_app/core/storage/secure_token_storage.dart';
import 'package:aquaverse_farmer_app/core/network/interceptors/auth_interceptor.dart';

const a = '11111111-1111-1111-1111-111111111111';
const b = '22222222-2222-2222-2222-222222222222';
String token(String subject, {String issuer = 'aquaverse-backend'}) =>
    'header.${base64Url.encode(utf8.encode(jsonEncode({'sub': subject, 'iss': issuer})))}.signature';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('namespace accepts only UUID subject and expected issuer', () {
    expect(SecureTokenStorage.accountIdFromToken(token(a)), a);
    expect(SecureTokenStorage.accountIdFromToken(token('../private')), isNull);
    expect(
      SecureTokenStorage.accountIdFromToken(token(a, issuer: 'other')),
      isNull,
    );
    expect(SecureTokenStorage.accountIdFromToken('bad-token'), isNull);
  });
  test(
    'old account client cannot send requests with new account token',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      const storage = FlutterSecureStorage();
      final tokens = SecureTokenStorage(
        secureStorage: storage,
        preferences: prefs,
      );
      await tokens.saveTokens(
        accessToken: token(a),
        refreshToken: '',
        expiresInSeconds: 3600,
        role: 'farmer',
      );
      final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'));
      dio.interceptors.add(
        AuthInterceptor(
          secureStorage: storage,
          preferences: prefs,
          expectedAccountId: a,
        ),
      );
      var dispatched = 0;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (o, h) {
            dispatched++;
            expect(o.headers['Authorization'], 'Bearer ${token(a)}');
            h.resolve(Response(requestOptions: o, statusCode: 200, data: {}));
          },
        ),
      );
      await dio.get('/v1/ponds');
      expect(dispatched, 1);
      await tokens.saveTokens(
        accessToken: token(b),
        refreshToken: '',
        expiresInSeconds: 3600,
        role: 'farmer',
      );
      await expectLater(dio.get('/v1/ponds'), throwsA(isA<DioException>()));
      expect(dispatched, 1);
      await tokens.clearTokens();
      await expectLater(dio.get('/v1/ponds'), throwsA(isA<DioException>()));
      expect(dispatched, 1);
      dio.close();
    },
  );
}
