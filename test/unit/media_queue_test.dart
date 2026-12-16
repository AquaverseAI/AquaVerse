import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:aquaverse_farmer_app/core/database/database.dart';
import 'package:aquaverse_farmer_app/core/models/models.dart';
import 'package:aquaverse_farmer_app/core/network/api_client.dart';
import 'package:aquaverse_farmer_app/core/repositories/media_repository.dart';
import 'package:aquaverse_farmer_app/core/sync/outbox_processor.dart';

class StorageApi implements ApiClient {
  int tickets = 0;
  int commits = 0;
  @override
  Future<MediaUploadUrlResponse> getUploadUrl(Map<String, dynamic> body) async {
    expect(body['pond_id'], 'test-pond');
    expect(body['client_log_id'], 'test-log');
    expect(body['size_bytes'], 3);
    tickets++;
    return MediaUploadUrlResponse(
      mediaId: 'server-media',
      uploadUrl: 'https://example.invalid/test',
      expiresAt: DateTime.now().add(const Duration(minutes: 1)),
    );
  }

  @override
  Future<MediaCommitResponse> commitMedia(
    String id, [
    Map<String, dynamic>? body,
  ]) async {
    expect(id, 'server-media');
    expect(body?['pond_id'], 'test-pond');
    commits++;
    if (commits == 1) {
      throw DioException(
        requestOptions: RequestOptions(path: '/commit'),
        response: Response(
          requestOptions: RequestOptions(path: '/commit'),
          statusCode: 409,
        ),
      );
    }
    return MediaCommitResponse(mediaId: id, status: 'committed');
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  test(
    'photo bytes survive DB restart; commit conflict retries without duplicate upload',
    () async {
      final dir = await Directory.systemTemp.createTemp('aqua-test-');
      final file = File('${dir.path}/test.sqlite');
      var db = AppDatabase.forTesting(NativeDatabase(file));
      try {
        await db.insertLocalLog(
          LocalLogsTableCompanion(
            clientLogId: const Value('test-log'),
            pondId: const Value('test-pond'),
            loggedAt: Value(DateTime.now()),
            photoUrlsJson: const Value('["local-test"]'),
            createdAt: Value(DateTime.now()),
          ),
        );
        await MediaRepository(db: db).queuePhoto(
          file: XFile.fromData(
            Uint8List.fromList([1, 2, 3]),
            name: 'test.jpg',
            mimeType: 'image/jpeg',
          ),
          pondId: 'test-pond',
          clientLogId: 'test-log',
          id: 'local-test',
        );
        await db.close();
        db = AppDatabase.forTesting(NativeDatabase(file));
        final pending = await db.getPendingOutboxItems();
        expect(
          base64Decode(
            jsonDecode(pending.single.payloadJson)['bytes'] as String,
          ),
          [1, 2, 3],
        );
        final api = StorageApi();
        final dio = Dio();
        var puts = 0;
        dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              puts++;
              expect(options.data, [1, 2, 3]);
              handler.resolve(
                Response(requestOptions: options, statusCode: 200),
              );
            },
          ),
        );
        final worker = MediaUploadWorker(db, api, dio);
        final processor = OutboxProcessor(
          db: db,
          api: api,
          mediaWorker: worker,
        );
        await processor.syncOutbox();
        expect((await db.getPendingOutboxItems()).single.retryCount, 1);
        await processor.syncOutbox();
        expect(await db.getPendingOutboxItems(), isEmpty);
        expect(api.tickets, 1);
        expect(puts, 1);
        expect(api.commits, 2);
        expect(
          jsonDecode(
            (await db.getLocalLogByClientLogId('test-log'))!.photoUrlsJson,
          ),
          ['server-media'],
        );
        dio.close();
      } finally {
        await db.close();
        await dir.delete(recursive: true);
      }
    },
  );
}
