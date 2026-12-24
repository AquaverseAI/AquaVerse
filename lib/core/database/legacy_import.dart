import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';

import 'database.dart';

/// The account the earlier version made up when it ran without a server.
const _madeUpAccount = 'usr-offline-1';

/// Moves entries that version 1.0.0 (one `aquaverse.sqlite` for every account)
/// saved on this phone into the queue of [userId]. Call it after a sync, when
/// the ponds in [db] are the ones the server shows this account.
///
/// The old file does not say who saved an entry. One is taken over only when
/// its pond is among those, and no other account is known to have used the
/// phone. Returns how many stay behind; the old file keeps them. That includes
/// everything saved in the build that ran without a server, whose ponds
/// (`pond-1`) were made up.
///
/// The old client ids are kept, so an entry the server already has, or a second
/// import after a crash, never becomes a second record.
Future<int> importLegacyEntries(AppDatabase db, String userId, File file) async {
  if (!file.existsSync()) return 0;
  // Outside a transaction, where SQLite does not allow it.
  await db.customStatement('ATTACH DATABASE ? AS legacy', [file.path]);
  final int left;
  try {
    await db.customStatement(
      'CREATE TABLE IF NOT EXISTS legacy.moved_entries (id TEXT PRIMARY KEY)',
    );
    left = await db.transaction(() => _import(db, userId));
  } finally {
    await db.customStatement('DETACH DATABASE legacy');
  }
  if (left == 0) await file.rename('${file.path}.imported');
  return left;
}

Future<int> _import(AppDatabase db, String userId) async {
  Future<List<Map<String, dynamic>>> rows(String table, [String where = '1']) async {
    final exists = await db.customSelect(
      "SELECT 1 FROM legacy.sqlite_master WHERE type = 'table' AND name = ?",
      variables: [Variable.withString(table)],
    ).get();
    if (exists.isEmpty) return const [];
    return [
      for (final row in await db.customSelect('SELECT * FROM legacy.$table WHERE $where').get())
        row.data,
    ];
  }

  // Whatever their status: "synced" may only mean accepted by the made-up
  // server, and the real one never stored the feed and deaths of an entry.
  // `logs_table` also holds downloaded entries, which are always "synced" (0).
  final logs = {
    for (final log in await rows('logs_table', 'sync_status <> 0')) log['id'] as String: log,
    for (final log in await rows('local_logs_table')) log['client_log_id'] as String: log,
  };
  for (final moved in await rows('moved_entries')) {
    logs.remove(moved['id']);
  }

  final others = {for (final user in await rows('cached_users_table')) user['id'] as String}
    ..removeAll([userId, _madeUpAccount]);
  if (others.isNotEmpty) return logs.length;

  final ponds = {
    for (final pond in await (db.select(db.records)
          ..where((r) => r.kind.equalsValue(RecordKind.pond) & r.state.equalsValue(SyncState.synced)))
        .get())
      pond.id,
  };
  var left = 0;
  for (final MapEntry(key: id, value: log) in logs.entries) {
    if (!ponds.contains(log['pond_id'])) {
      left++;
      continue;
    }
    await _queueLog(db, id, log);
    await db.customStatement('INSERT INTO legacy.moved_entries VALUES (?)', [id]);
  }

  final actions = await rows(
    'outbox_table',
    "status <> 'synced' AND entity_type IN ('alert_ack', 'alert_feedback') "
        'AND id NOT IN (SELECT id FROM legacy.moved_entries)',
  );
  for (final action in actions) {
    final payload = jsonDecode(action['payload_json'] as String) as Map<String, dynamic>;
    final alertId = payload['alert_id'] as String;
    if (await db.getRecord(RecordKind.alert, alertId) == null) continue;
    final isRating = action['entity_type'] == 'alert_feedback';
    await _queue(
      db,
      RecordKind.alert,
      alertId,
      at: _time(action['created_at']),
      path: '/v1/alerts/$alertId/${isRating ? 'feedback' : 'ack'}',
      body: isRating
          ? {'useful': payload['useful'], 'false_positive': payload['false_positive']}
          : const {},
    );
    await db.customStatement('INSERT INTO legacy.moved_entries VALUES (?)', [action['id']]);
  }
  return left;
}

/// One old entry held a reading, feed and deaths together.
Future<void> _queueLog(AppDatabase db, String id, Map<String, dynamic> log) async {
  final pondId = log['pond_id'] as String;
  final at = _time(log['logged_at']);
  final base = {'pond_id': pondId, 'recorded_at': at.toIso8601String()};

  T? choice<T>(Object? index, List<T> values) =>
      index is int && index >= 0 && index < values.length ? values[index] : null;
  final water = choice(log['water_color'], const ['good', 'average', 'bad']);
  final notes = [
    if (water != null) 'Water colour: $water',
    if ((log['notes'] as String?)?.trim() case final text? when text.isNotEmpty) text,
  ].join('. ');

  final reading = {
    ...base,
    'ph': ?log['ph'],
    'dissolved_oxygen_mgl': ?log['dissolved_oxygen'],
    'temperature_c': ?log['temperature'],
    'salinity_ppt': ?log['salinity'],
    if (notes.isNotEmpty) 'notes': notes,
  };
  if (reading.length > base.length) {
    await _add(db, RecordKind.log, id, at, '/v1/logs', 'client_log_id', reading);
  }

  final feed = log['feed_given_kg'] as num?;
  if (feed != null && feed > 0) {
    await _add(db, RecordKind.feeding, '$id-feed', at, '/v1/feeding', 'client_id', {
      ...base,
      'quantity_kg': feed,
      'tray_status': ?choice(log['feed_tray'], const ['empty', 'partial', 'full']),
    });
  }

  final deaths = log['mortality_count'] as int?;
  if (deaths != null && deaths > 0) {
    await _add(db, RecordKind.mortality, '$id-deaths', at, '/v1/mortality', 'client_id', {
      ...base,
      'count': deaths,
    });
  }
}

Future<void> _add(
  AppDatabase db,
  RecordKind kind,
  String id,
  DateTime at,
  String path,
  String idField,
  Map<String, dynamic> fields,
) async {
  if (await db.getRecord(kind, id) != null) return;
  await db.putRecord(
    kind,
    {...fields, 'id': id, 'source': 'manual'},
    id: id,
    pondId: fields['pond_id'] as String,
    occurredAt: at,
    state: SyncState.pending,
  );
  await _queue(
    db,
    kind,
    id,
    at: at,
    path: path,
    body: {...fields, idField: id},
    pondId: fields['pond_id'] as String,
  );
}

Future<void> _queue(
  AppDatabase db,
  RecordKind kind,
  String recordId, {
  required DateTime at,
  required String path,
  required Map<String, dynamic> body,
  String? pondId,
}) =>
    db.into(db.outbox).insert(OutboxCompanion.insert(
          kind: kind,
          recordId: recordId,
          pondId: Value(pondId),
          method: 'POST',
          path: path,
          body: jsonEncode(body),
          createdAt: at,
        ));

/// The old database stored seconds since 1970.
DateTime _time(Object? seconds) =>
    DateTime.fromMillisecondsSinceEpoch((seconds! as int) * 1000, isUtc: true);
