import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:aquaverse_farmer_app/core/models/models.dart';
import 'package:aquaverse_farmer_app/core/storage/secure_token_storage.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

typedef Reply = (int status, Object? body);

/// Answers Dio requests in memory, so the real client, interceptors and engine
/// run unchanged on top of it.
class FakeBackend implements HttpClientAdapter {
  FakeBackend(this.handler);

  /// Throw [offline] to simulate having no connection.
  Reply Function(RequestOptions request, Object? body) handler;
  final requests = <RequestOptions>[];

  /// While set, answers wait for it, as on a slow connection.
  Completer<void>? hold;

  static final offline = StateError('offline');

  Dio dio() => Dio(BaseOptions(baseUrl: 'http://test'))..httpClientAdapter = this;

  Iterable<RequestOptions> sent(String method, String path) =>
      requests.where((r) => r.method == method && r.path == path);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    await Future<void>.delayed(Duration.zero);
    await hold?.future;
    final Reply reply;
    try {
      reply = handler(options, options.data);
    } on StateError catch (e) {
      throw DioException.connectionError(requestOptions: options, reason: e.message);
    }
    return ResponseBody.fromString(
      jsonEncode(reply.$2),
      reply.$1,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> emptyPage([Map<String, dynamic> rows = const {}]) => {
      for (final key in const [
        'logs', 'feeding', 'mortality', 'alerts', //
        'visits', 'interventions', 'notifications', 'advisories',
      ])
        key: <Object>[],
      'ponds': null,
      'next_since': '2026-12-22T10:00:00Z',
      'has_more': false,
      ...rows,
    };

Map<String, dynamic> pondSummary(
  String id, {
  String status = 'good',
  DateTime? lastReadingAt,
  bool simulated = false,
}) =>
    {
      'pond': {'id': id, 'name': 'Pond $id', 'district': 'Nagapattinam'},
      'status': status,
      'latest': {
        if (lastReadingAt != null)
          'dissolved_oxygen_mgl': {
            'value': 5.2,
            'recorded_at': lastReadingAt.toUtc().toIso8601String(),
            'source': simulated ? 'simulated' : 'sensor',
          },
      },
      'last_reading_at': lastReadingAt?.toUtc().toIso8601String(),
      'is_stale': lastReadingAt == null,
      'has_simulated_data': simulated,
      'risk': {'score': lastReadingAt == null ? null : 0.1, 'level': 'low'},
      'open_alerts': 0,
      'feed_kg_7d': null,
      'deaths_7d': null,
    };

SessionTokens tokens(String access, String refresh) =>
    SessionTokens(accessToken: access, refreshToken: refresh, expiresIn: 3600, role: 'farmer');

/// Secure storage held in memory; call before creating the storage.
SecureTokenStorage memoryTokenStorage() {
  FlutterSecureStorage.setMockInitialValues({});
  return const SecureTokenStorage(FlutterSecureStorage());
}
