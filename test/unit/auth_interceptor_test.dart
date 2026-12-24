import 'package:aquaverse_farmer_app/core/network/interceptors/auth_interceptor.dart';
import 'package:aquaverse_farmer_app/core/storage/secure_token_storage.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_backend.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SecureTokenStorage storage;
  late FakeBackend backend;
  late Dio dio;
  var ended = 0;

  setUp(() async {
    ended = 0;
    storage = memoryTokenStorage();
    await storage.saveTokens(tokens('old', 'r1'));
    backend = FakeBackend((request, body) {
      if (request.path == '/v1/auth/token/refresh') {
        return (
          200,
          {'access_token': 'new', 'refresh_token': 'r2', 'expires_in': 3600, 'role': 'farmer'},
        );
      }
      return request.headers['Authorization'] == 'Bearer new' ? (200, {'ok': true}) : (401, {});
    });
    dio = backend.dio();
    dio.interceptors.add(AuthInterceptor(
      storage: storage,
      plainDio: backend.dio(),
      onSessionEnded: () async => ended++,
    ));
  });

  test('refreshes once for requests that fail together, then repeats them', () async {
    final replies = await Future.wait([
      dio.post<Map<String, dynamic>>('/v1/logs', data: {'ph': 8}),
      dio.get<Map<String, dynamic>>('/v1/ponds'),
      dio.get<Map<String, dynamic>>('/v1/alerts'),
    ]);
    expect(replies.map((r) => r.statusCode), everyElement(200));
    expect(backend.sent('POST', '/v1/auth/token/refresh'), hasLength(1));
    expect(backend.sent('POST', '/v1/logs').last.data, {'ph': 8});
    expect((await storage.read())!.refreshToken, 'r2');
  });

  test('ends the session only when the server refuses the refresh', () async {
    final answer = backend.handler;
    backend.handler = (r, b) =>
        r.path == '/v1/auth/token/refresh' ? (401, {'detail': 'ended'}) : answer(r, b);
    await expectLater(dio.get<dynamic>('/v1/ponds'), throwsA(isA<DioException>()));
    expect(ended, 1);
  });

  test('losing the connection during a refresh keeps the session', () async {
    final answer = backend.handler;
    backend.handler = (r, b) =>
        r.path == '/v1/auth/token/refresh' ? throw FakeBackend.offline : answer(r, b);
    await expectLater(
      dio.get<dynamic>('/v1/ponds'),
      throwsA(isA<DioException>().having((e) => e.response, 'response', isNull)),
    );
    expect(ended, 0);
    expect((await storage.read())!.refreshToken, 'r1');
  });

  test('uses a token another isolate already refreshed', () async {
    final answer = backend.handler;
    backend.handler = (r, b) {
      if (r.path == '/v1/ponds' && r.headers['Authorization'] == 'Bearer old') {
        storage.saveTokens(tokens('new', 'r2'));
      }
      return answer(r, b);
    };
    expect((await dio.get<dynamic>('/v1/ponds')).statusCode, 200);
    expect(backend.sent('POST', '/v1/auth/token/refresh'), isEmpty);
  });

  test('sign-in requests carry no token and are not repeated', () async {
    await expectLater(dio.post<dynamic>('/v1/auth/otp/verify'), throwsA(isA<DioException>()));
    expect(backend.requests, hasLength(1));
    expect(backend.requests.single.headers.containsKey('Authorization'), isFalse);
  });
}
