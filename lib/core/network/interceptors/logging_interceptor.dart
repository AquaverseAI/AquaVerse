import 'package:dio/dio.dart';
import 'dart:developer' as developer;

class LoggingInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    developer.log('REQUEST: ${options.method}', name: 'AquaVerse.API');
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    developer.log('RESPONSE: ${response.statusCode}', name: 'AquaVerse.API');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    developer.log('ERROR: ${err.type}', name: 'AquaVerse.API');
    handler.next(err);
  }
}
