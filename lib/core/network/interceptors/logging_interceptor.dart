import 'dart:developer' as developer;

import 'package:dio/dio.dart';

/// Development-only request trace. Bodies, headers and query values are never
/// logged: they hold codes, tokens, phone numbers and farm records.
class LoggingInterceptor extends Interceptor {
  static void _log(String line) => developer.log(line, name: 'AquaVerse.API');

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    final request = response.requestOptions;
    _log('${response.statusCode} ${request.method} ${request.path}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final request = err.requestOptions;
    _log('${err.response?.statusCode ?? err.type.name} ${request.method} ${request.path}');
    handler.next(err);
  }
}
