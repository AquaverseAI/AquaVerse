import 'dart:convert';

import 'package:drift/drift.dart';

import 'connection/connection.dart' as connection;

part 'database.g.dart';

/// Kinds of record kept on the phone. The names are stored, so don't rename.
enum RecordKind {
  pond,
  log,
  feeding,
  mortality,
  alert,
  visit,
  intervention,
  notification,
  advisory,
  crop,
}

enum SyncState {
  synced,

  /// Saved here and waiting to be sent.
  pending,

  /// The server refused it; the person has to decide what to do.
  rejected,
}

/// Everything the app shows offline, as the server's own JSON.
class Records extends Table {
  TextColumn get kind => textEnum<RecordKind>()();
  TextColumn get id => text()();
  TextColumn get pondId => text().nullable()();
  DateTimeColumn get occurredAt => dateTime()();
  TextColumn get json => text()();
  TextColumn get state => textEnum<SyncState>()();

  @override
  Set<Column> get primaryKey => {kind, id};
}

/// Requests waiting to be sent, oldest first. A row leaves this table only when
/// the server has acknowledged it or the person discards it.
@DataClassName('OutboxItem')
class Outbox extends Table {
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get kind => textEnum<RecordKind>()();
  TextColumn get recordId => text()();
  TextColumn get pondId => text().nullable()();
  TextColumn get method => text()();
  TextColumn get path => text()();
  TextColumn get body => text()();

  /// The record before this change, to restore if it is discarded.
  TextColumn get previousJson => text().nullable()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get nextAttemptAt => dateTime().nullable()();
  BoolColumn get rejected => boolean().withDefault(const Constant(false))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
}

@DataClassName('PhotoUpload')
class PhotoUploads extends Table {
  TextColumn get id => text()();
  TextColumn get pondId => text()();
  TextColumn get logClientId => text().nullable()();
  TextColumn get filePath => text()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get nextAttemptAt => dateTime().nullable()();
  BoolColumn get rejected => boolean().withDefault(const Constant(false))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// One database file per signed-in user, so accounts sharing a phone can never
/// see each other's farm, and unsent work survives signing out.
@DriftDatabase(tables: [Records, Outbox, PhotoUploads, Settings])
class AppDatabase extends _$AppDatabase {
  AppDatabase(String userId) : super(connection.openConnection('farm_$userId'));
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await customStatement(
            'CREATE INDEX records_by_pond ON records (kind, pond_id, occurred_at DESC)',
          );
        },
        beforeOpen: (_) async {
          // Background sync opens the same file from another isolate.
          await customStatement('PRAGMA journal_mode = WAL');
          await customStatement('PRAGMA busy_timeout = 5000');
        },
      );

  // ── Records ───────────────────────────────────────────────────────────────
  SimpleSelectStatement<$RecordsTable, Record> _query(RecordKind kind, String? pondId, int? limit) {
    final query = select(records)
      ..where((r) => r.kind.equalsValue(kind))
      ..orderBy([(r) => OrderingTerm.desc(r.occurredAt)]);
    if (pondId != null) query.where((r) => r.pondId.equals(pondId));
    if (limit != null) query.limit(limit);
    return query;
  }

  Stream<List<Record>> watchRecords(RecordKind kind, {String? pondId, int? limit}) =>
      _query(kind, pondId, limit).watch();

  /// Readings taken after [since] that the server has not refused.
  Stream<List<Record>> watchReadingsSince(DateTime since) => (_query(RecordKind.log, null, null)
        ..where((r) =>
            r.occurredAt.isBiggerThanValue(since.toUtc()) &
            r.state.equalsValue(SyncState.rejected).not()))
      .watch();

  Future<Record?> getRecord(RecordKind kind, String id) => (select(records)
        ..where((r) => r.kind.equalsValue(kind) & r.id.equals(id)))
      .getSingleOrNull();

  Future<void> putRecord(
    RecordKind kind,
    Map<String, dynamic> json, {
    required String id,
    required DateTime occurredAt,
    required SyncState state,
    String? pondId,
  }) =>
      into(records).insertOnConflictUpdate(RecordsCompanion.insert(
        kind: kind,
        id: id,
        pondId: Value(pondId),
        // Compared as text or integers by SQLite: always store UTC.
        occurredAt: occurredAt.toUtc(),
        json: jsonEncode(json),
        state: state,
      ));

  Future<void> setRecordState(RecordKind kind, String id, SyncState state) => (update(records)
        ..where((r) => r.kind.equalsValue(kind) & r.id.equals(id)))
      .write(RecordsCompanion(state: Value(state)));

  Future<void> deleteRecord(RecordKind kind, String id) =>
      (delete(records)..where((r) => r.kind.equalsValue(kind) & r.id.equals(id))).go();

  // ── Outbox ────────────────────────────────────────────────────────────────
  Future<List<OutboxItem>> outboxItems() =>
      (select(outbox)..orderBy([(o) => OrderingTerm.asc(o.seq)])).get();

  Future<OutboxItem?> outboxItem(int seq) =>
      (select(outbox)..where((o) => o.seq.equals(seq))).getSingleOrNull();

  Stream<List<OutboxItem>> watchOutbox() =>
      (select(outbox)..orderBy([(o) => OrderingTerm.asc(o.seq)])).watch();

  Stream<List<PhotoUpload>> watchPhotos() => select(photoUploads).watch();

  Future<void> deleteOutboxItem(int seq) =>
      (delete(outbox)..where((o) => o.seq.equals(seq))).go();

  Future<void> updateOutboxItem(int seq, OutboxCompanion changes) =>
      (update(outbox)..where((o) => o.seq.equals(seq))).write(changes);

  Future<void> updatePhoto(String id, PhotoUploadsCompanion changes) =>
      (update(photoUploads)..where((p) => p.id.equals(id))).write(changes);

  // ── Settings ──────────────────────────────────────────────────────────────
  Future<String?> getSetting(String key) async =>
      (await (select(settings)..where((s) => s.key.equals(key))).getSingleOrNull())?.value;

  Future<void> putSetting(String key, String value) =>
      into(settings).insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  /// Called on sign-out: removes the farm data but keeps unsent entries.
  Future<void> forgetSyncedData() => transaction(() async {
        await (delete(records)..where((r) => r.state.equalsValue(SyncState.synced))).go();
        await delete(settings).go();
      });
}
