import 'package:dio/dio.dart';
import '../../config/environment_config.dart';

/// Test credentials are entered at runtime, never bundled in the APK.
void attachRemoteTestAccess(Dio dio) {
  if (!EnvironmentConfig.isRemoteTest) return;
  final origin = Uri.parse(EnvironmentConfig.apiBaseUrl);
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final target = options.uri;
        final access = EnvironmentConfig.remoteTestAccess;
        if (access == null ||
            target.scheme != 'https' ||
            target.host != origin.host ||
            target.port != origin.port) {
          handler.reject(
            DioException(
              requestOptions: options,
              type: DioExceptionType.cancel,
              message: 'Remote test access or origin invalid',
            ),
          );
          return;
        }
        options.followRedirects = false;
        options.headers['X-AquaVerse-Test-Access'] = access;
        options.headers['ngrok-skip-browser-warning'] = 'true';
        handler.next(options);
      },
    ),
  );
}
