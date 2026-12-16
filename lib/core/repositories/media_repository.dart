import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../config/environment_config.dart';
import '../database/database.dart';
import '../network/api_client.dart';
import '../providers/providers.dart';

/// Persists the actual bytes, rather than temporary camera/browser file paths.
class MediaRepository {
  final AppDatabase db;
  MediaRepository({required this.db});
  Future<void> queuePhoto({
    required XFile file,
    required String pondId,
    required String clientLogId,
    required String id,
  }) async {
    if (pondId.isEmpty || clientLogId.isEmpty) {
      throw StateError('Pond and log are required');
    }
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty || bytes.length > 10 * 1024 * 1024) {
      throw StateError('Photo must be nonempty and at most 10 MB');
    }
    final name = file.name;
    final mime =
        file.mimeType ??
        (name.toLowerCase().endsWith('.png')
            ? 'image/png'
            : name.toLowerCase().endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg');
    await db.insertOutboxItem(
      OutboxTableCompanion(
        id: Value(id),
        clientLogId: Value(clientLogId),
        entityType: const Value('media_upload'),
        payloadJson: Value(
          jsonEncode({
            'pond_id': pondId,
            'client_log_id': clientLogId,
            'filename': name.isEmpty ? '${const Uuid().v4()}.jpg' : name,
            'mime_type': mime,
            'bytes': base64Encode(bytes),
          }),
        ),
        createdAt: Value(DateTime.now()),
        status: const Value('pending'),
      ),
    );
  }
}

/// Runs only on saved outbox items. Persists the upload stage before each retry.
class MediaUploadWorker {
  final AppDatabase db;
  final ApiClient api;
  final Dio rawDio;
  MediaUploadWorker(this.db, this.api, this.rawDio);
  Future<void> upload(OutboxTableData item) async {
    final payload = jsonDecode(item.payloadJson) as Map<String, dynamic>;
    final bytes = base64Decode(payload['bytes'] as String);
    final body = {
      'pond_id': payload['pond_id'],
      'client_log_id': item.clientLogId,
    };
    var mediaId = payload['media_id'] as String?;
    if (mediaId != null && payload['uploaded'] == true) {
      final result = await api.commitMedia(mediaId, body);
      if (result.status != 'committed') throw StateError('Commit unconfirmed');
    } else {
      final ticket = await api.getUploadUrl({
        ...body,
        'filename': payload['filename'],
        'mime_type': payload['mime_type'],
        'size_bytes': bytes.length,
      });
      mediaId = ticket.mediaId;
      final uri = Uri.tryParse(ticket.uploadUrl);
      if (uri == null ||
          !uri.hasAuthority ||
          (uri.scheme != 'https' &&
              !(EnvironmentConfig.isDevelopment && uri.scheme == 'http'))) {
        throw StateError('Invalid storage URL');
      }
      await rawDio.put(
        ticket.uploadUrl,
        data: bytes,
        options: Options(headers: {'Content-Type': payload['mime_type']}),
      );
      payload['media_id'] = mediaId;
      payload['uploaded'] = true;
      await db.updateOutboxPayload(item.id, jsonEncode(payload));
      final result = await api.commitMedia(mediaId, body);
      if (result.status != 'committed') throw StateError('Commit unconfirmed');
    }
    await db.transaction(() async {
      await db.replaceLocalPhotoReference(item.clientLogId, item.id, mediaId!);
      payload.remove('bytes');
      await db.updateOutboxPayload(item.id, jsonEncode(payload));
      await db.markOutboxSynced(item.id);
    });
  }
}

final mediaRepositoryProvider = Provider<MediaRepository>(
  (ref) => MediaRepository(db: ref.watch(databaseProvider)),
);
