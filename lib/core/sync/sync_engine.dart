import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart';

import '../data/sent_photos.dart';
import '../database/database.dart';
import '../models/models.dart';
import '../network/api_client.dart';
import '../network/api_failure.dart';

class SyncOutcome {
  const SyncOutcome({this.failure, this.newNotifications = const []});

  /// Null only when the server answered every step.
  final ApiFailure? failure;

  /// Unread notifications this run brought in for the first time.
  final List<AppNotification> newNotifications;
}

/// The only code that sends farm records or stores what the server returns.
///
/// Every queued request carries a client id the server remembers, so sending
/// one twice (a lost reply, two isolates) never creates a second record.
class SyncEngine {
  SyncEngine({
    required this.db,
    required this.api,
    required this.dio,
    required this.uploadDio,
    this.sentPhotos = const SentPhotos(),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// Where a photo goes once the server has it.
  final SentPhotos sentPhotos;

  static const lastSyncKey = 'last_sync_at';
  static const _cursorKey = 'sync_since';

  /// Ponds that became visible and whose older records are still to be fetched.
  static const _backfillKey = 'sync_backfill';

  /// With more new ponds than this (an officer's new district), fetching
  /// everything again takes fewer requests than going pond by pond.
  static const _maxBackfill = 20;
  static const _keepLogsFor = Duration(days: 60);

  /// Response field, record kind, time field, client id field.
  static const _collections = [
    ('logs', RecordKind.log, 'recorded_at', 'client_log_id'),
    ('feeding', RecordKind.feeding, 'recorded_at', 'client_id'),
    ('mortality', RecordKind.mortality, 'recorded_at', 'client_id'),
    ('alerts', RecordKind.alert, 'created_at', null),
    ('visits', RecordKind.visit, 'scheduled_for', null),
    ('interventions', RecordKind.intervention, 'updated_at', null),
    ('notifications', RecordKind.notification, 'created_at', null),
    ('advisories', RecordKind.advisory, 'issued_at', null),
  ];

  final AppDatabase db;
  final ApiClient api;
  final Dio dio;

  /// Talks to the file store with pre-signed URLs, so it must not carry the
  /// access token.
  final Dio uploadDio;
  final DateTime Function() _now;

  Future<SyncOutcome>? _running;
  bool _runAgain = false;

  /// Sends what is queued, then fetches what changed. Calls made while a run is
  /// in progress share it, and make it go round once more.
  Future<SyncOutcome> run() {
    if (_running != null) {
      _runAgain = true;
      return _running!;
    }
    return _running = _loop().whenComplete(() => _running = null);
  }

  Future<SyncOutcome> _loop() async {
    final arrived = <AppNotification>[];
    while (true) {
      _runAgain = false;
      ApiFailure? failure;
      try {
        failure = await _push();
        arrived.addAll(await _pull());
        await db.putSetting(lastSyncKey, _now().toUtc().toIso8601String());
      } on DioException catch (e) {
        failure = ApiFailure.from(e);
      }
      if (failure != null || !_runAgain) {
        return SyncOutcome(failure: failure, newNotifications: arrived);
      }
    }
  }

  // ── Sending ───────────────────────────────────────────────────────────────
  /// Throws when offline or signed out: nothing else would get through either.
  Future<ApiFailure?> _push() async {
    // Ponds whose queue is held up. Later entries may depend on earlier ones,
    // such as a reading for a pond that has not been created yet.
    final held = <String>{};
    ApiFailure? failure;

    for (final queued in await db.outboxItems()) {
      // Sending an earlier entry can change or remove a later one.
      final item = await db.outboxItem(queued.seq);
      if (item == null) continue;
      final pond = item.pondId;
      if (item.rejected) {
        if (item.kind == RecordKind.pond && pond != null) held.add(pond);
        continue;
      }
      if (pond != null && held.contains(pond)) continue;
      if (_notDue(item.nextAttemptAt)) {
        if (pond != null) held.add(pond);
        continue;
      }
      try {
        final response = await dio.request<dynamic>(
          item.path,
          data: jsonDecode(item.body),
          options: Options(method: item.method),
        );
        await _acknowledge(item, response.data);
      } on DioException catch (e) {
        final reason = ApiFailure.from(e);
        if (reason.kind == FailureKind.offline || reason.kind == FailureKind.signedOut) rethrow;
        if (pond != null) held.add(pond);
        if (reason.kind.isRetryable) {
          failure = reason;
          await db.updateOutboxItem(
            item.seq,
            OutboxCompanion(
              attempts: Value(item.attempts + 1),
              nextAttemptAt: Value(_nextAttempt(item.attempts, reason)),
              lastError: Value(reason.detail ?? reason.kind.name),
            ),
          );
        } else {
          await db.transaction(() async {
            await db.updateOutboxItem(
              item.seq,
              OutboxCompanion(
                rejected: const Value(true),
                attempts: Value(item.attempts + 1),
                lastError: Value(reason.detail ?? reason.kind.name),
              ),
            );
            await db.setRecordState(item.kind, item.recordId, SyncState.rejected);
          });
          if (item.kind != RecordKind.pond) held.remove(pond);
        }
      }
    }
    return await _uploadPhotos(held) ?? failure;
  }

  Future<void> _acknowledge(OutboxItem item, Object? body) => db.transaction(() async {
        await db.deleteOutboxItem(item.seq);
        final later = [
          for (final other in await db.outboxItems())
            if (other.kind == item.kind && other.recordId == item.recordId) other,
        ];
        final json = body is Map<String, dynamic> ? body : null;

        if (item.kind == RecordKind.visit && json != null) {
          // Later edits were made on top of this one, not against it.
          for (final edit in later) {
            final edited = jsonDecode(edit.body) as Map<String, dynamic>;
            edited['base_updated_at'] = json['updated_at'];
            await db.updateOutboxItem(edit.seq, OutboxCompanion(body: Value(jsonEncode(edited))));
          }
        }
        if (later.isNotEmpty) return;

        final collection = _collections.where((c) => c.$2 == item.kind).firstOrNull;
        if (json == null || json['id'] is! String || json[collection?.$3] is! String) {
          return db.setRecordState(item.kind, item.recordId, SyncState.synced);
        }
        final id = json['id'] as String;
        if (id != item.recordId) await db.deleteRecord(item.kind, item.recordId);
        await db.putRecord(
          item.kind,
          json,
          id: id,
          pondId: json['pond_id'] as String?,
          occurredAt: DateTime.parse(json[collection!.$3] as String),
          state: SyncState.synced,
        );
      });

  Future<ApiFailure?> _uploadPhotos(Set<String> held) async {
    ApiFailure? failure;
    for (final photo in await db.select(db.photoUploads).get()) {
      if (photo.rejected || held.contains(photo.pondId) || _notDue(photo.nextAttemptAt)) continue;
      final file = File(photo.filePath);
      try {
        if (!file.existsSync()) {
          throw const ApiFailure(FailureKind.notFound, detail: 'The photo file is missing.');
        }
        final bytes = await file.readAsBytes();
        final target = await api.createUpload({
          // The same photo again after a lost reply, not a second one.
          'id': photo.id,
          'pond_id': photo.pondId,
          'filename': '${photo.id}.jpg',
          'mime_type': 'image/jpeg',
          'size_bytes': bytes.length,
          'client_log_id': ?photo.logClientId,
          'taken_at': photo.createdAt.toUtc().toIso8601String(),
        });
        if (target.uploadUrl case final url?) {
          try {
            await uploadDio.put<void>(
              url,
              data: Stream.value(bytes),
              options: Options(
                headers: {'Content-Type': 'image/jpeg', 'Content-Length': bytes.length},
              ),
            );
          } on DioException catch (e) {
            // An expired link is worth another try with a new one.
            throw ApiFailure(FailureKind.server, detail: 'Upload failed (${e.type.name})');
          }
          await api.commitUpload(target.mediaId, {
            'pond_id': photo.pondId,
            'client_log_id': ?photo.logClientId,
          });
        }
        await (db.delete(db.photoUploads)..where((p) => p.id.equals(photo.id))).go();
        await sentPhotos.keep(target.mediaId, file);
      } on Object catch (e) {
        if (e is! DioException && e is! ApiFailure && e is! FileSystemException) rethrow;
        final reason = ApiFailure.from(e);
        if (reason.kind == FailureKind.offline || reason.kind == FailureKind.signedOut) rethrow;
        failure = reason;
        await db.updatePhoto(
          photo.id,
          PhotoUploadsCompanion(
            attempts: Value(photo.attempts + 1),
            nextAttemptAt: Value(_nextAttempt(photo.attempts, reason)),
            rejected: Value(!reason.kind.isRetryable),
            lastError: Value(reason.detail ?? reason.kind.name),
          ),
        );
      }
    }
    return failure;
  }

  bool _notDue(DateTime? at) => at != null && at.isAfter(_now());

  DateTime _nextAttempt(int attempts, ApiFailure reason) {
    final seconds = min(30 * pow(2, min(attempts, 7)).toInt(), 3600);
    final wait = Duration(seconds: seconds + Random().nextInt(1 + seconds ~/ 4));
    final asked = reason.retryAfter;
    return _now().toUtc().add(asked != null && asked > wait ? asked : wait);
  }

  // ── Fetching ──────────────────────────────────────────────────────────────
  Future<List<AppNotification>> _pull() async {
    final since = await db.getSetting(_cursorKey);
    final firstSync = since == null;
    final arrived = await _fetch(since, isFirst: firstSync);
    final added = await _backfillPonds();
    if (added.length > _maxBackfill) {
      arrived.addAll(await _fetch(null));
      await db.putSetting(_backfillKey, '[]');
    } else {
      for (final pondId in added) {
        try {
          await _fetch(null, pondId: pondId);
        } on DioException catch (e) {
          // Taken away again in the meantime.
          final gone = {FailureKind.forbidden, FailureKind.notFound};
          if (!gone.contains(ApiFailure.from(e).kind)) rethrow;
        }
        final rest = (await _backfillPonds())..remove(pondId);
        await db.putSetting(_backfillKey, jsonEncode(rest));
      }
    }
    await (db.delete(db.records)
          ..where((r) =>
              r.kind.equalsValue(RecordKind.log) &
              r.state.equalsValue(SyncState.synced) &
              r.occurredAt.isSmallerThanValue(_now().toUtc().subtract(_keepLogsFor))))
        .go();
    return firstSync ? const [] : arrived;
  }

  Future<List<AppNotification>> _fetch(
    String? since, {
    String? pondId,
    bool isFirst = false,
  }) async {
    final arrived = <AppNotification>[];
    var cursor = since;
    while (true) {
      final page = await api.sync(cursor, pondId: pondId) as Map<String, dynamic>;
      arrived.addAll(await db.transaction(() => _store(page, isWhole: pondId == null, isFirst: isFirst)));
      cursor = page['next_since'] as String;
      if (page['has_more'] != true) return arrived;
    }
  }

  Future<List<String>> _backfillPonds() async =>
      (jsonDecode(await db.getSetting(_backfillKey) ?? '[]') as List).cast<String>();

  /// Replaces the ponds on this phone with [visible]. Records of a pond that
  /// was taken away go with it, except entries that were never sent.
  Future<void> _replacePonds(Set<String> visible, {required bool isFirst}) async {
    final before = await (db.select(db.records)
          ..where((r) => r.kind.equalsValue(RecordKind.pond)))
        .get();
    final kept = {
      ...visible,
      for (final pond in before)
        if (pond.state != SyncState.synced) pond.id,
    };
    await (db.delete(db.records)
          ..where((r) =>
              r.state.equalsValue(SyncState.synced) &
              (r.kind.equalsValue(RecordKind.pond) |
                  // A notification is addressed to the person, not to the pond.
                  (r.kind.equalsValue(RecordKind.notification).not() &
                      r.pondId.isNotNull() &
                      r.pondId.isNotIn(kept)))))
        .go();

    if (isFirst) return; // Everything came with it.
    final added = visible.difference({for (final pond in before) pond.id});
    final waiting = {...await _backfillPonds(), ...added}.intersection(visible);
    await db.putSetting(_backfillKey, jsonEncode([...waiting]));
  }

  /// [isWhole] is false for the records of a single pond, which leave the
  /// cursor alone.
  Future<List<AppNotification>> _store(
    Map<String, dynamic> page, {
    required bool isWhole,
    required bool isFirst,
  }) async {
    // A record changed on this phone keeps that change until it has been sent.
    final unsent = {
      for (final r in await (db.select(db.records)
            ..where((r) => r.state.equalsValue(SyncState.synced).not()))
          .get())
        (r.kind, r.id),
    };
    final knownNotifications = {
      for (final r in await (db.select(db.records)
            ..where((r) => r.kind.equalsValue(RecordKind.notification)))
          .get())
        r.id,
    };
    final arrived = <AppNotification>[];
    final fetchedAt = _now().toUtc();

    // Only the last page has them.
    final ponds = (page['ponds'] as List?)?.cast<Map<String, dynamic>>();
    String idOf(Map<String, dynamic> summary) =>
        (summary['pond'] as Map<String, dynamic>)['id'] as String;
    if (ponds != null) await _replacePonds(ponds.map(idOf).toSet(), isFirst: isFirst);

    await db.batch((batch) {
      void put(RecordKind kind, String id, String? pondId, DateTime at, Map<String, dynamic> json) {
        if (unsent.contains((kind, id))) return;
        batch.insert(
          db.records,
          RecordsCompanion.insert(
            kind: kind,
            id: id,
            pondId: Value(pondId),
            occurredAt: at.toUtc(),
            json: jsonEncode(json),
            state: SyncState.synced,
          ),
          onConflict: DoUpdate((_) => RecordsCompanion(
                pondId: Value(pondId),
                occurredAt: Value(at.toUtc()),
                json: Value(jsonEncode(json)),
                state: const Value(SyncState.synced),
              )),
        );
      }

      for (final summary in ponds ?? const <Map<String, dynamic>>[]) {
        final id = idOf(summary);
        put(RecordKind.pond, id, id, fetchedAt, summary);
      }
      for (final (field, kind, timeField, clientField) in _collections) {
        for (final row in (page[field] as List).cast<Map<String, dynamic>>()) {
          final id = row['id'] as String;
          final clientId = clientField == null ? null : row[clientField] as String?;
          if (clientId != null && clientId != id) {
            // Our own entry, already stored by the server though its reply was lost.
            batch.deleteWhere(
              db.records,
              (r) => r.kind.equalsValue(kind) & r.id.equals(clientId),
            );
          }
          put(kind, id, row['pond_id'] as String?, DateTime.parse(row[timeField] as String), row);
          if (kind == RecordKind.notification &&
              row['read_at'] == null &&
              !knownNotifications.contains(id)) {
            arrived.add(AppNotification.fromJson(row));
          }
        }
      }
      if (isWhole) {
        batch.insert(
          db.settings,
          SettingsCompanion.insert(key: _cursorKey, value: page['next_since'] as String),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
    return arrived;
  }

  /// Officers' raw readings for one pond; these are not part of /sync.
  Future<void> loadPondLogs(String pondId) async {
    final page = await api.getLogs(pondId, 200) as Map<String, dynamic>;
    for (final row in (page['items'] as List).cast<Map<String, dynamic>>()) {
      await db.putRecord(
        RecordKind.log,
        row,
        id: row['id'] as String,
        pondId: pondId,
        occurredAt: DateTime.parse(row['recorded_at'] as String),
        state: SyncState.synced,
      );
    }
  }
}
