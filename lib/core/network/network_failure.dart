import 'package:dio/dio.dart';

bool isTransportFailure(Object error) =>
    error is DioException &&
    error.response == null &&
    const [
      DioExceptionType.connectionError,
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
    ].contains(error.type);
