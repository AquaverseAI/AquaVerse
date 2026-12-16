import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aquaverse_farmer_app/core/config/environment_config.dart';
import 'package:aquaverse_farmer_app/core/network/interceptors/remote_test_interceptor.dart';

void main() {
  test('remote test access requires a debug test build and a valid code', () {
    expect(EnvironmentConfig.setRemoteTestAccess('invalid'), isFalse);
    final renderCode = '${List.filled(43, 'B').join()}=';
    expect(
      EnvironmentConfig.setRemoteTestAccess(renderCode),
      EnvironmentConfig.isRemoteTest,
    );
    final code = List.filled(64, 'a').join();
    expect(
      EnvironmentConfig.setRemoteTestAccess(code),
      EnvironmentConfig.isRemoteTest,
    );
    expect(
      EnvironmentConfig.remoteTestAccess,
      EnvironmentConfig.isRemoteTest ? code : null,
    );
  });

  test('test access is only attached to the configured HTTPS origin', () async {
    final dio = Dio(BaseOptions(baseUrl: EnvironmentConfig.apiBaseUrl));
    final code = List.filled(64, 'a').join();
    EnvironmentConfig.setRemoteTestAccess(code);
    attachRemoteTestAccess(dio);
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: options.headers['X-AquaVerse-Test-Access'],
            ),
          );
        },
      ),
    );
    final response = await dio.get('/v1/health');
    expect(response.data, EnvironmentConfig.isRemoteTest ? code : null);
    if (EnvironmentConfig.isRemoteTest) {
      await expectLater(
        dio.get('https://unrelated.invalid/v1/health'),
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.cancel,
          ),
        ),
      );
    }
    dio.close();
  });
}
