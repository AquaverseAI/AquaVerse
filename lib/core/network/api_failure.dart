import 'package:dio/dio.dart';

enum FailureKind {
  offline,
  signedOut,
  forbidden,
  notFound,
  conflict,
  invalid,
  rateLimited,
  server;

  /// Whether sending the same request again later could succeed.
  bool get isRetryable => switch (this) {
        offline || signedOut || rateLimited || server => true,
        forbidden || notFound || conflict || invalid => false,
      };
}

/// What went wrong with a request, in terms a screen can act on.
class ApiFailure implements Exception {
  const ApiFailure(this.kind, {this.detail, this.retryAfter});

  final FailureKind kind;

  /// The server's explanation, in English. Shown only as supporting text.
  final String? detail;
  final Duration? retryAfter;

  factory ApiFailure.from(Object error) {
    if (error is ApiFailure) return error;
    if (error is! DioException) return ApiFailure(FailureKind.server, detail: '$error');
    final response = error.response;
    if (response == null) return const ApiFailure(FailureKind.offline);
    final seconds = int.tryParse(response.headers.value('retry-after') ?? '');
    return ApiFailure(
      switch (response.statusCode ?? 500) {
        401 => FailureKind.signedOut,
        403 => FailureKind.forbidden,
        404 || 410 => FailureKind.notFound,
        408 || 425 => FailureKind.server,
        409 => FailureKind.conflict,
        429 => FailureKind.rateLimited,
        >= 400 && < 500 => FailureKind.invalid,
        _ => FailureKind.server,
      },
      detail: _detail(response.data),
      retryAfter: seconds == null ? null : Duration(seconds: seconds),
    );
  }

  static String? _detail(Object? body) {
    if (body is! Map) return null;
    final detail = body['detail'];
    return detail is String ? detail : null;
  }

  @override
  String toString() => 'ApiFailure(${kind.name}${detail == null ? '' : ': $detail'})';
}
