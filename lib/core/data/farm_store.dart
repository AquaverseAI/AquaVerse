import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../database/database.dart';
import '../models/models.dart';
import 'parameters.dart';

/// A record together with whether the server has it yet.
class Entry<T> {
  const Entry(this.value, this.id, this.state);

  final T value;
  final String id;
  final SyncState state;
}

/// [summary] with readings the server has not judged yet. Without a connection
/// the farmer's own newest measurement has to count, above all a bad one.
PondSummary withNewerReadings(PondSummary summary, Iterable<PondLog> logs, DateTime now) {
  final latest = {...summary.latest};
  for (final log in logs.where((l) => l.pondId == summary.pond.id)) {
    for (final parameter in Parameter.values) {
      final value = log.value(parameter.key);
      final known = latest[parameter.key];
      if (value == null || (known != null && !log.recordedAt.isAfter(known.recordedAt))) continue;
      latest[parameter.key] =
          Reading(value: value, recordedAt: log.recordedAt, source: log.source);
    }
  }
  final oxygen = latest[Parameter.oxygen.key];
  if (oxygen == null || identical(oxygen, summary.latest[Parameter.oxygen.key])) {
    return summary.copyWith(latest: latest);
  }
  // Only ever more urgent than the server's view: clearing a warning is its job.
  final species = Species.of(summary.pond.species);
  final measured = now.difference(oxygen.recordedAt) > PondSummary.freshFor
      ? PondStatus.good
      : oxygen.value < species.oxygenLethal
          ? PondStatus.critical
          : oxygen.value < species.oxygenLimit
              ? PondStatus.watch
              : PondStatus.good;
  return summary.copyWith(
    latest: latest,
    status: measured.index < summary.status.index ? measured : summary.status,
    lastReadingAt: oxygen.recordedAt,
    isStale: false,
  );
}

/// What the screens read and write. Every write is saved on the phone first and
/// queued in the same transaction, so nothing depends on being online.
class FarmStore {
  FarmStore(this._db, {required void Function() onQueued, DateTime Function()? now})
      : _onQueued = onQueued,
        _now = now ?? DateTime.now;

  static const _uuid = Uuid();

  final AppDatabase _db;
  final void Function() _onQueued;
  final DateTime Function() _now;

  // ── Reading ───────────────────────────────────────────────────────────────
  Stream<List<Entry<T>>> _watch<T>(
    RecordKind kind,
    T Function(Map<String, dynamic>) parse, {
    String? pondId,
    int? limit,
  }) =>
      _db.watchRecords(kind, pondId: pondId, limit: limit).map((rows) => [
            for (final row in rows)
              Entry(parse(jsonDecode(row.json) as Map<String, dynamic>), row.id, row.state),
          ]);

  Stream<List<Entry<PondSummary>>> watchPonds() => _watch(RecordKind.pond, PondSummary.fromJson);

  Stream<List<PondLog>> watchRecentReadings() =>
      _db.watchReadingsSince(_now().subtract(PondSummary.freshFor)).map((rows) => [
            for (final row in rows)
              PondLog.fromJson(jsonDecode(row.json) as Map<String, dynamic>),
          ]);

  Stream<List<Entry<PondLog>>> watchLogs(String pondId, {int limit = 400}) =>
      _watch(RecordKind.log, PondLog.fromJson, pondId: pondId, limit: limit);

  Stream<List<Entry<FeedingRecord>>> watchFeeding(String pondId) =>
      _watch(RecordKind.feeding, FeedingRecord.fromJson, pondId: pondId);

  Stream<List<Entry<MortalityRecord>>> watchMortality(String pondId) =>
      _watch(RecordKind.mortality, MortalityRecord.fromJson, pondId: pondId);

  Stream<List<Entry<Crop>>> watchCrops(String pondId) =>
      _watch(RecordKind.crop, Crop.fromJson, pondId: pondId);

  Stream<List<Entry<PondAlert>>> watchAlerts() => _watch(RecordKind.alert, PondAlert.fromJson);

  Stream<List<Entry<FieldVisit>>> watchVisits() => _watch(RecordKind.visit, FieldVisit.fromJson);

  Stream<List<Entry<Intervention>>> watchInterventions() =>
      _watch(RecordKind.intervention, Intervention.fromJson);

  Stream<List<Entry<AppNotification>>> watchNotifications() =>
      _watch(RecordKind.notification, AppNotification.fromJson);

  Stream<List<Entry<Advisory>>> watchAdvisories() =>
      _watch(RecordKind.advisory, Advisory.fromJson);

  Stream<List<OutboxItem>> watchOutbox() => _db.watchOutbox();
  Stream<List<PhotoUpload>> watchPhotos() => _db.watchPhotos();

  // ── Writing ───────────────────────────────────────────────────────────────
  static Map<String, dynamic> _clean(Map<String, dynamic> json) =>
      {...json}..removeWhere((_, value) => value == null);

  Future<void> _queue({
    required RecordKind kind,
    required String id,
    required String method,
    required String path,
    required Map<String, dynamic> body,
    required Map<String, dynamic> record,
    required DateTime occurredAt,
    String? pondId,
    String? previousJson,
  }) async {
    await _db.transaction(() async {
      await _db.putRecord(
        kind,
        record,
        id: id,
        pondId: pondId,
        occurredAt: occurredAt,
        state: SyncState.pending,
      );
      await _db.into(_db.outbox).insert(OutboxCompanion.insert(
            kind: kind,
            recordId: id,
            pondId: Value(pondId),
            method: method,
            path: path,
            body: jsonEncode(body),
            previousJson: Value(previousJson),
            createdAt: _now().toUtc(),
          ));
    });
    _onQueued();
  }

  /// Applies [changes] to a stored record and queues the matching request.
  Future<void> _queueChange(
    RecordKind kind,
    String id, {
    required String method,
    required String path,
    required Map<String, dynamic> changes,
    required Map<String, dynamic> body,
  }) async {
    final row = await _db.getRecord(kind, id);
    if (row == null) throw StateError('No ${kind.name} $id on this phone');
    await _queue(
      kind: kind,
      id: id,
      method: method,
      path: path,
      body: body,
      record: {...jsonDecode(row.json) as Map<String, dynamic>, ...changes},
      occurredAt: row.occurredAt,
      pondId: row.pondId,
      previousJson: row.json,
    );
  }

  /// Returns the client id, which photos taken with the reading refer to.
  Future<String> addReading({
    required String pondId,
    required DateTime at,
    required Map<String, double> values,
    String? notes,
  }) async {
    final id = _uuid.v4();
    final fields = _clean({
      'pond_id': pondId,
      'recorded_at': at.toUtc().toIso8601String(),
      ...values,
      'notes': notes,
    });
    await _queue(
      kind: RecordKind.log,
      id: id,
      pondId: pondId,
      method: 'POST',
      path: '/v1/logs',
      body: {...fields, 'client_log_id': id},
      record: {...fields, 'id': id, 'source': 'manual'},
      occurredAt: at,
    );
    return id;
  }

  Future<void> addFeeding({
    required String pondId,
    required DateTime at,
    required double quantityKg,
    String? trayStatus,
    String? feedType,
  }) =>
      _addRecord(RecordKind.feeding, '/v1/feeding', pondId, at, {
        'quantity_kg': quantityKg,
        'tray_status': trayStatus,
        'feed_type': feedType,
      });

  Future<void> addMortality({
    required String pondId,
    required DateTime at,
    required int count,
    String? signs,
  }) =>
      _addRecord(RecordKind.mortality, '/v1/mortality', pondId, at, {
        'count': count,
        'signs': signs,
      });

  Future<void> _addRecord(
    RecordKind kind,
    String path,
    String pondId,
    DateTime at,
    Map<String, dynamic> values,
  ) {
    // Its own id, even when saved with a reading: the server ties one client
    // id to one record.
    final id = _uuid.v4();
    final fields = _clean({
      'pond_id': pondId,
      'recorded_at': at.toUtc().toIso8601String(),
      ...values,
    });
    return _queue(
      kind: kind,
      id: id,
      pondId: pondId,
      method: 'POST',
      path: path,
      body: {...fields, 'client_id': id},
      record: {...fields, 'id': id, 'source': 'manual'},
      occurredAt: at,
    );
  }

  Future<String> createPond({
    required String name,
    required String district,
    String? species,
    double? areaHectares,
    double? depthMeters,
    String? village,
  }) async {
    final id = _uuid.v4();
    final fields = _clean({
      'id': id,
      'name': name,
      'species': species,
      'area_hectares': areaHectares,
      'depth_meters': depthMeters,
      'village': village,
    });
    await _queue(
      kind: RecordKind.pond,
      id: id,
      pondId: id,
      method: 'POST',
      path: '/v1/ponds',
      body: fields,
      record: {
        'pond': {...fields, 'district': district},
        'status': 'unknown',
        'latest': <String, dynamic>{},
        'is_stale': true,
        'has_simulated_data': false,
        'risk': <String, dynamic>{},
        'open_alerts': 0,
      },
      occurredAt: _now(),
    );
    return id;
  }

  Future<void> startCrop({
    required String pondId,
    required String species,
    required DateTime stockingDate,
    int? stocked,
  }) {
    final id = _uuid.v4();
    final fields = _clean({
      'id': id,
      'species': species,
      'stocking_date': _date(stockingDate),
      'post_larvae_count': stocked,
    });
    return _queue(
      kind: RecordKind.crop,
      id: id,
      pondId: pondId,
      method: 'POST',
      path: '/v1/ponds/$pondId/crops',
      body: fields,
      record: {...fields, 'pond_id': pondId, 'status': 'active'},
      occurredAt: stockingDate,
    );
  }

  /// Ends the running crop. The server sends crops only inside the pond, so the
  /// local copy is written from [crop].
  Future<void> finishCrop(Crop crop) {
    final running = _clean({
      'id': crop.id,
      'pond_id': crop.pondId,
      'species': crop.species,
      'stocking_date': _date(crop.stockingDate),
      'post_larvae_count': crop.postLarvaeCount,
      'status': 'active',
    });
    final changes = {'status': 'harvested', 'actual_harvest_date': _date(_now())};
    return _queue(
      kind: RecordKind.crop,
      id: crop.id,
      pondId: crop.pondId,
      method: 'PATCH',
      path: '/v1/crops/${crop.id}',
      body: changes,
      record: {...running, ...changes},
      occurredAt: crop.stockingDate,
      previousJson: jsonEncode(running),
    );
  }

  Future<String> planVisit({
    required String pondId,
    required DateTime at,
    String? purpose,
  }) async {
    final id = _uuid.v4();
    final fields = _clean({
      'id': id,
      'pond_id': pondId,
      'scheduled_for': at.toUtc().toIso8601String(),
      'purpose': purpose,
    });
    await _queue(
      kind: RecordKind.visit,
      id: id,
      pondId: pondId,
      method: 'POST',
      path: '/v1/visits',
      body: {...fields, 'client_id': id},
      record: {...fields, 'status': 'planned'},
      occurredAt: at,
    );
    return id;
  }

  Future<void> completeVisit(
    FieldVisit visit, {
    required String observations,
    String? recommendations,
    DateTime? followUpOn,
  }) {
    final changes = _clean({
      'status': 'completed',
      'completed_at': _now().toUtc().toIso8601String(),
      'observations': observations,
      'recommendations': recommendations,
      'follow_up_on': followUpOn == null ? null : _date(followUpOn),
    });
    return _changeVisit(visit, changes);
  }

  Future<void> cancelVisit(FieldVisit visit) => _changeVisit(visit, {'status': 'cancelled'});

  Future<void> _changeVisit(FieldVisit visit, Map<String, dynamic> changes) => _queueChange(
        RecordKind.visit,
        visit.id,
        method: 'PATCH',
        path: '/v1/visits/${visit.id}',
        changes: changes,
        body: _clean({
          ...changes,
          'base_updated_at': visit.updatedAt?.toUtc().toIso8601String(),
        }),
      );

  Future<void> createIntervention({
    required String pondId,
    required String kind,
    required String instructions,
    DateTime? dueAt,
    String? visitId,
  }) {
    final id = _uuid.v4();
    final fields = _clean({
      'id': id,
      'pond_id': pondId,
      'visit_id': visitId,
      'kind': kind,
      'instructions': instructions,
      'due_at': dueAt?.toUtc().toIso8601String(),
    });
    return _queue(
      kind: RecordKind.intervention,
      id: id,
      pondId: pondId,
      method: 'POST',
      path: '/v1/interventions',
      body: {...fields, 'client_id': id},
      record: {...fields, 'status': 'open'},
      occurredAt: _now(),
    );
  }

  Future<void> resolveIntervention(String id, {required bool done, String? note}) {
    final body = _clean({'status': done ? 'done' : 'declined', 'outcome_note': note});
    return _queueChange(
      RecordKind.intervention,
      id,
      method: 'POST',
      path: '/v1/interventions/$id/resolve',
      changes: {...body, 'resolved_at': _now().toUtc().toIso8601String()},
      body: body,
    );
  }

  Future<void> acknowledgeAlert(String id) => _queueChange(
        RecordKind.alert,
        id,
        method: 'POST',
        path: '/v1/alerts/$id/ack',
        changes: {'acked': true},
        body: const {},
      );

  Future<void> rateAlert(String id, {required bool wasRight}) => _queueChange(
        RecordKind.alert,
        id,
        method: 'POST',
        path: '/v1/alerts/$id/feedback',
        changes: {'feedback_useful': wasRight},
        body: {'useful': wasRight, 'false_positive': !wasRight},
      );

  Future<void> markNotificationRead(String id) => _queueChange(
        RecordKind.notification,
        id,
        method: 'POST',
        path: '/v1/notifications/$id/read',
        changes: {'read_at': _now().toUtc().toIso8601String()},
        body: const {},
      );

  /// Keeps our own copy: the picker's file can be cleaned up by the system.
  Future<void> addPhoto({
    required String pondId,
    required File file,
    required DateTime takenAt,
  }) async {
    final id = _uuid.v4();
    final folder = Directory(p.join((await getApplicationDocumentsDirectory()).path, 'photos'));
    await folder.create(recursive: true);
    final copy = await file.copy(p.join(folder.path, '$id.jpg'));
    await _db.into(_db.photoUploads).insert(PhotoUploadsCompanion.insert(
          id: id,
          pondId: pondId,
          filePath: copy.path,
          createdAt: takenAt.toUtc(),
        ));
    _onQueued();
  }

  // ── Entries the server refused ────────────────────────────────────────────
  /// Sends it again as it is. For a visit someone else changed, this means
  /// "keep my version".
  Future<void> retry(OutboxItem item) async {
    final body = jsonDecode(item.body) as Map<String, dynamic>..remove('base_updated_at');
    await _db.transaction(() async {
      await _db.updateOutboxItem(
        item.seq,
        OutboxCompanion(
          body: Value(jsonEncode(body)),
          rejected: const Value(false),
          attempts: const Value(0),
          nextAttemptAt: const Value(null),
          lastError: const Value(null),
        ),
      );
      await _db.setRecordState(item.kind, item.recordId, SyncState.pending);
    });
    _onQueued();
  }

  /// Drops the entry and anything queued on top of it.
  Future<void> discard(OutboxItem item) => _db.transaction(() async {
        final creates = item.previousJson == null;
        for (final other in await _db.outboxItems()) {
          final sameRecord = other.kind == item.kind && other.recordId == item.recordId;
          final onDroppedPond =
              creates && item.kind == RecordKind.pond && other.pondId == item.recordId;
          if (!(sameRecord && other.seq >= item.seq) && !onDroppedPond) continue;
          await _db.deleteOutboxItem(other.seq);
          if (onDroppedPond) await _db.deleteRecord(other.kind, other.recordId);
        }
        if (creates) return _db.deleteRecord(item.kind, item.recordId);
        await (_db.update(_db.records)
              ..where((r) => r.kind.equalsValue(item.kind) & r.id.equals(item.recordId)))
            .write(RecordsCompanion(
          json: Value(item.previousJson!),
          state: const Value(SyncState.synced),
        ));
      });

  Future<void> discardPhoto(PhotoUpload photo) async {
    await (_db.delete(_db.photoUploads)..where((p) => p.id.equals(photo.id))).go();
    final file = File(photo.filePath);
    if (file.existsSync()) await file.delete();
  }

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
