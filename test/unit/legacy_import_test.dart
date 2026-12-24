import 'dart:convert';
import 'dart:io';

import 'package:aquaverse_farmer_app/core/database/database.dart';
import 'package:aquaverse_farmer_app/core/database/legacy_import.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// `legacy_v4.sqlite` was written by the database code of version 1.0.0. All of
/// it is for `pond-1`: entries that were queued, refused, interrupted and
/// "synced", one from before the queue existed, a downloaded one, and an
/// acknowledged and rated alert.
void main() {
  late Directory folder;
  late File old;
  late AppDatabase db;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('legacy');
    old = await File('test/fixtures/legacy_v4.sqlite').copy('${folder.path}/aquaverse.sqlite');
    db = AppDatabase.forTesting(NativeDatabase(File('${folder.path}/farm.sqlite')));
  });
  tearDown(() async {
    await db.close();
    await folder.delete(recursive: true);
  });

  Future<void> serverShows(RecordKind kind, String id) => db.putRecord(
        kind,
        {'id': id},
        id: id,
        occurredAt: DateTime.utc(2026, 12, 23),
        state: SyncState.synced,
      );

  void usedBy(List<String> accounts) {
    final legacy = sqlite3.open(old.path);
    for (final id in accounts) {
      legacy.execute(
        "INSERT INTO cached_users_table (id, role, synced_at) VALUES (?, 'farmer', 0)",
        [id],
      );
    }
    legacy.close();
  }

  Future<Map<String, Map<String, dynamic>>> queued() async => {
        for (final item in await db.outboxItems())
          '${item.path} ${item.recordId}': jsonDecode(item.body) as Map<String, dynamic>,
      };

  test('everything saved here is queued once the server shows its pond', () async {
    usedBy(['me']);
    await serverShows(RecordKind.pond, 'pond-1');
    await serverShows(RecordKind.alert, 'alert-1');
    expect(await importLegacyEntries(db, 'me', old), 0);
    const at = {'pond_id': 'pond-1', 'recorded_at': '2026-12-20T06:00:00.000Z'};
    expect(await queued(), {
      '/v1/logs queued': {
        ...at,
        'ph': 7.9,
        'dissolved_oxygen_mgl': 4.2,
        'temperature_c': 29.5,
        'salinity_ppt': 14.0,
        'notes': 'Water colour: bad. after rain',
        'client_log_id': 'queued',
      },
      '/v1/feeding queued-feed': {
        ...at,
        'quantity_kg': 12.5,
        'tray_status': 'partial',
        'client_id': 'queued-feed',
      },
      '/v1/mortality queued-deaths': {...at, 'count': 3, 'client_id': 'queued-deaths'},
      '/v1/logs refused': {...at, 'dissolved_oxygen_mgl': 3.1, 'client_log_id': 'refused'},
      '/v1/feeding interrupted-feed': {
        ...at,
        'quantity_kg': 8.0,
        'client_id': 'interrupted-feed',
      },
      '/v1/logs sent': {...at, 'ph': 8.0, 'client_log_id': 'sent'},
      '/v1/logs ancient': {
        ...at,
        'ph': 8.1,
        'notes': 'Water colour: average',
        'client_log_id': 'ancient',
      },
      '/v1/alerts/alert-1/ack alert-1': <String, dynamic>{},
      '/v1/alerts/alert-1/feedback alert-1': {'useful': false, 'false_positive': true},
    });
    final shown = await db.watchRecords(RecordKind.log, pondId: 'pond-1').first;
    expect(shown.map((r) => r.id).toSet(), {'queued', 'refused', 'sent', 'ancient'});
    expect(shown.every((r) => r.state == SyncState.pending), isTrue);
  });

  test('a finished import is not repeated, and an interrupted one adds nothing twice', () async {
    await serverShows(RecordKind.pond, 'pond-1');
    final copy = await old.copy('${folder.path}/again.sqlite');
    await importLegacyEntries(db, 'me', old);
    expect(old.existsSync(), isFalse);
    expect(File('${old.path}.imported').existsSync(), isTrue);
    final before = (await db.outboxItems()).length;
    expect(await importLegacyEntries(db, 'me', old), 0);

    // As if the app had been stopped before the old file was put aside.
    await importLegacyEntries(db, 'me', copy);
    expect(await db.outboxItems(), hasLength(before));
  });

  test('entries of the build without a server stay, as its ponds were made up', () async {
    usedBy(['usr-offline-1']);
    await serverShows(RecordKind.pond, 'c0ffee00-0000-4000-8000-000000000001');
    expect(await importLegacyEntries(db, 'me', old), 5);
    expect(await db.outboxItems(), isEmpty);
    expect(old.existsSync(), isTrue);
  });

  test('entries stay when somebody else used the phone, even for a shared pond', () async {
    usedBy(['me', 'someone-else']);
    await serverShows(RecordKind.pond, 'pond-1');
    expect(await importLegacyEntries(db, 'me', old), 5);
    expect(await db.outboxItems(), isEmpty);
  });

  test('what was moved is not moved again while the rest waits', () async {
    final legacy = sqlite3.open(old.path)
      ..execute("UPDATE local_logs_table SET pond_id = 'other' WHERE client_log_id = 'refused'");
    legacy.close();
    await serverShows(RecordKind.pond, 'pond-1');
    expect(await importLegacyEntries(db, 'me', old), 1);
    // Sent and acknowledged: the phone no longer knows them by their old ids.
    await db.delete(db.outbox).go();
    await (db.delete(db.records)..where((r) => r.state.equalsValue(SyncState.pending))).go();
    expect(await importLegacyEntries(db, 'me', old), 1);
    expect(await db.outboxItems(), isEmpty);
    await serverShows(RecordKind.pond, 'other');
    expect(await importLegacyEntries(db, 'me', old), 0);
    expect((await db.outboxItems()).single.recordId, 'refused');
  });

  test('a phone without the earlier version has nothing to import', () async {
    await old.delete();
    expect(await importLegacyEntries(db, 'me', old), 0);
    expect(folder.listSync().map((f) => f.path), isNot(contains(old.path)));
  });
}
