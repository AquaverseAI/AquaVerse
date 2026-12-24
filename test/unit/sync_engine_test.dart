import 'dart:convert';
import 'dart:io';

import 'package:aquaverse_farmer_app/core/data/farm_store.dart';
import 'package:aquaverse_farmer_app/core/data/sent_photos.dart';
import 'package:aquaverse_farmer_app/core/database/database.dart';
import 'package:aquaverse_farmer_app/core/models/models.dart';
import 'package:aquaverse_farmer_app/core/network/api_client.dart';
import 'package:aquaverse_farmer_app/core/network/api_failure.dart';
import 'package:aquaverse_farmer_app/core/sync/sync_engine.dart';
import 'package:dio/dio.dart' show RequestOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_backend.dart';

void main() {
  late Directory photoFolder;
  setUp(() async => photoFolder = await Directory.systemTemp.createTemp('sent'));
  tearDown(() => photoFolder.delete(recursive: true));

  late AppDatabase db;
  late FakeBackend backend;
  late SyncEngine engine;
  late FarmStore store;
  late Reply Function(RequestOptions request, Map<String, dynamic> body) onWrite;
  late Map<String, dynamic> page;
  var now = DateTime.utc(2026, 12, 22, 9);

  setUp(() {
    now = DateTime.utc(2026, 12, 22, 9);
    page = emptyPage();
    onWrite = (request, body) => (
          201,
          {...body, 'source': 'manual', 'id': 'srv-${body['client_log_id'] ?? body['client_id']}'},
        );
    db = AppDatabase.forTesting(NativeDatabase.memory());
    backend = FakeBackend((request, body) {
      if (request.path == '/v1/sync') return (200, page);
      return onWrite(request, body as Map<String, dynamic>);
    });
    final dio = backend.dio();
    engine = SyncEngine(
      db: db,
      api: ApiClient(dio),
      dio: dio,
      uploadDio: backend.dio(),
      sentPhotos: SentPhotos(folder: () async => photoFolder),
      now: () => now,
    );
    store = FarmStore(db, onQueued: () {}, now: () => now);
  });
  tearDown(() => db.close());

  Future<void> addReading([String pond = 'p1']) =>
      store.addReading(pondId: pond, at: now, values: {'ph': 7.9});
  Future<List<Entry<PondLog>>> logs([String pond = 'p1']) => store.watchLogs(pond).first;

  test('an entry saved offline is shown as waiting and is sent later', () async {
    backend.handler = (_, _) => throw FakeBackend.offline;
    await addReading();
    final offline = await engine.run();
    expect(offline.failure!.kind, FailureKind.offline);
    expect((await logs()).single.state, SyncState.pending);
    expect((await db.outboxItems()).single.attempts, 0);
    expect(await db.getSetting(SyncEngine.lastSyncKey), isNull);

    backend.handler = (r, b) =>
        r.path == '/v1/sync' ? (200, page) : onWrite(r, b! as Map<String, dynamic>);
    expect((await engine.run()).failure, isNull);
    final sent = (await logs()).single;
    expect(sent.state, SyncState.synced);
    expect(sent.id, startsWith('srv-'));
    expect(await db.outboxItems(), isEmpty);
  });

  test('sends the field names and UTC times the server accepts', () async {
    await store.addReading(
      pondId: 'p1',
      at: DateTime.utc(2026, 12, 22, 9).toLocal(),
      values: {'dissolved_oxygen_mgl': 4.5},
      notes: 'green',
    );
    await engine.run();
    final body = backend.sent('POST', '/v1/logs').single.data as Map;
    expect(body.keys.toSet(), {
      'pond_id', 'recorded_at', 'dissolved_oxygen_mgl', 'notes', 'client_log_id', //
    });
    expect(body['recorded_at'], '2026-12-22T09:00:00.000Z');
  });

  test('a retry reuses the client id', () async {
    await addReading();
    onWrite = (_, _) => (503, {});
    expect((await engine.run()).failure!.kind, FailureKind.server);
    onWrite = (_, body) => (200, {...body, 'id': 'srv'});
    await engine.run();
    expect(backend.sent('POST', '/v1/logs'), hasLength(1), reason: 'waits before retrying');
    now = now.add(const Duration(hours: 2));
    await engine.run();
    final ids = backend.sent('POST', '/v1/logs').map((r) => (r.data as Map)['client_log_id']);
    expect(ids, hasLength(2));
    expect(ids.toSet(), hasLength(1));
  });

  test('an entry the server stored before its reply was lost is not doubled', () async {
    await addReading();
    final clientId = (await db.outboxItems()).single.recordId;
    final row = {
      'id': 'srv-1',
      'pond_id': 'p1',
      'recorded_at': '2026-12-22T09:00:00Z',
      'ph': 7.9,
      'source': 'manual',
      'client_log_id': clientId,
    };
    onWrite = (_, _) => (200, row);
    page = emptyPage({
      'logs': [row],
    });
    await engine.run();
    expect((await logs()).map((l) => l.id), ['srv-1']);
  });

  for (final status in [401, 408, 429, 500]) {
    test('HTTP $status never marks an entry as refused', () async {
      await addReading();
      onWrite = (_, _) => (status, {});
      await engine.run();
      expect((await db.outboxItems()).single.rejected, isFalse);
      expect((await logs()).single.state, SyncState.pending);
    });
  }

  for (final status in [403, 409, 422]) {
    test('HTTP $status is shown to the person, not treated as sent', () async {
      await addReading();
      onWrite = (_, _) => (status, {'detail': 'No'});
      await engine.run();
      final item = (await db.outboxItems()).single;
      expect((item.rejected, item.lastError), (true, 'No'));
      expect((await logs()).single.state, SyncState.rejected);

      await store.discard(item);
      expect(await logs(), isEmpty);
      expect(await db.outboxItems(), isEmpty);
    });
  }

  test('readings wait for the pond they belong to', () async {
    final pond = await store.createPond(name: 'New', district: 'Nagapattinam');
    await addReading(pond);
    await addReading('other');
    onWrite = (r, body) =>
        r.path == '/v1/ponds' ? (500, {}) : (201, {...body, 'id': 'srv-${body['pond_id']}'});
    await engine.run();
    final sent = backend.sent('POST', '/v1/logs').map((r) => (r.data as Map)['pond_id']);
    expect(sent, ['other']);
    expect((await logs(pond)).single.state, SyncState.pending);
  });

  test('discarding a refused pond discards what was queued for it', () async {
    final pond = await store.createPond(name: 'New', district: 'Nagapattinam');
    await addReading(pond);
    await store.discard((await db.outboxItems()).first);
    expect(await db.outboxItems(), isEmpty);
    expect(await logs(pond), isEmpty);
  });

  test('server data does not overwrite a change that was not sent yet', () async {
    Map<String, dynamic> alert(bool acked) => {
          'id': 'a1',
          'pond_id': 'p1',
          'alert_type': 'low_dissolved_oxygen',
          'severity': 'high',
          'title': 't',
          'message': 'm',
          'suppressed': false,
          'acked': acked,
          'created_at': '2026-12-22T08:00:00Z',
        };
    page = emptyPage({
      'alerts': [alert(false)],
    });
    await engine.run();
    await store.acknowledgeAlert('a1');
    onWrite = (_, _) => (503, {});
    await engine.run();
    var stored = (await store.watchAlerts().first).single;
    expect((stored.value.acked, stored.state), (true, SyncState.pending));

    await store.discard((await db.outboxItems()).single);
    stored = (await store.watchAlerts().first).single;
    expect((stored.value.acked, stored.state), (false, SyncState.synced));
  });

  test('two offline edits to one visit do not conflict with each other', () async {
    await db.putRecord(
      RecordKind.visit,
      {
        'id': 'v1',
        'pond_id': 'p1',
        'status': 'planned',
        'scheduled_for': '2026-12-22T09:00:00Z',
        'updated_at': '2026-12-20T00:00:00Z',
      },
      id: 'v1',
      pondId: 'p1',
      occurredAt: now,
      state: SyncState.synced,
    );
    final visit = (await store.watchVisits().first).single.value;
    await store.completeVisit(visit, observations: 'Green water');
    await store.cancelVisit(visit);
    var version = 21;
    onWrite = (_, body) => (
          200,
          {
            'id': 'v1',
            'pond_id': 'p1',
            'scheduled_for': '2026-12-22T09:00:00Z',
            'status': body['status'],
            'updated_at': '2026-12-${version++}T00:00:00Z',
          },
        );
    await engine.run();
    final bases = backend
        .sent('PATCH', '/v1/visits/v1')
        .map((r) => ((r.data as Map)['base_updated_at'] as String).substring(0, 10));
    expect(bases, ['2026-12-20', '2026-12-21']);
    expect((await store.watchVisits().first).single.value.status, 'cancelled');
  });

  test('follows pages until the server has no more', () async {
    final cursors = <String?>[];
    backend.handler = (request, _) {
      cursors.add(request.queryParameters['since'] as String?);
      return (
        200,
        emptyPage({'next_since': 'c${cursors.length}', 'has_more': cursors.length < 3}),
      );
    };
    await engine.run();
    await engine.run();
    expect(cursors, [null, 'c1', 'c2', 'c3']);
  });

  test('ponds no longer assigned disappear', () async {
    page = emptyPage({
      'ponds': [pondSummary('a'), pondSummary('b')],
    });
    await engine.run();
    page = emptyPage({
      'ponds': [pondSummary('b')],
    });
    await engine.run();
    expect((await store.watchPonds().first).map((p) => p.id), ['b']);
  });

  test('a pond taken away takes its records with it, but not unsent entries', () async {
    Map<String, dynamic> feeding(String id, String pond) => {
          'id': id,
          'pond_id': pond,
          'recorded_at': '2026-12-22T08:00:00Z',
          'quantity_kg': 4,
          'source': 'manual',
        };
    page = emptyPage({
      'ponds': [pondSummary('a'), pondSummary('b')],
      'feeding': [feeding('fa', 'a'), feeding('fb', 'b')],
    });
    await engine.run();
    onWrite = (_, _) => (503, {});
    await addReading('a');
    page = emptyPage({
      'ponds': [pondSummary('b')],
    });
    await engine.run();
    expect(await store.watchFeeding('a').first, isEmpty);
    expect(await store.watchFeeding('b').first, hasLength(1));
    expect(await logs('a'), hasLength(1));
    expect(await db.outboxItems(), hasLength(1));
  });

  test('a page without ponds leaves the ponds alone', () async {
    page = emptyPage({
      'ponds': [pondSummary('a')],
    });
    await engine.run();
    page = emptyPage({'ponds': null});
    await engine.run();
    expect(await store.watchPonds().first, hasLength(1));
  });

  test('a new pond brings its older records, even after a failed attempt', () async {
    page = emptyPage({
      'ponds': [pondSummary('a')],
    });
    await engine.run();
    expect(backend.requests.where((r) => r.queryParameters['pond_id'] != null), isEmpty);

    page = emptyPage({
      'ponds': [pondSummary('a'), pondSummary('b')],
      'next_since': 'later',
    });
    var works = false;
    backend.handler = (request, _) {
      final pond = request.queryParameters['pond_id'];
      if (pond == null) return (200, page);
      expect((pond, request.queryParameters['since']), ('b', null));
      if (!works) return (503, {});
      return (
        200,
        emptyPage({
          'ponds': null,
          'next_since': 'long ago',
          'mortality': [
            {
              'id': 'm1',
              'pond_id': 'b',
              'recorded_at': '2026-11-01T08:00:00Z',
              'count': 2,
              'source': 'manual',
            },
          ],
        }),
      );
    };
    expect((await engine.run()).failure, isNotNull);
    works = true;
    expect((await engine.run()).failure, isNull);
    expect(await store.watchMortality('b').first, hasLength(1));

    backend.requests.clear();
    await engine.run();
    expect(backend.requests.single.queryParameters, {'since': 'later'});
  });

  test('a photo the server already has is not uploaded again', () async {
    final folder = await Directory.systemTemp.createTemp('photo');
    addTearDown(() => folder.delete(recursive: true));
    final file = await File('${folder.path}/x.jpg').writeAsBytes([1, 2, 3]);
    await db.into(db.photoUploads).insert(PhotoUploadsCompanion.insert(
          id: 'photo-1',
          pondId: 'p1',
          filePath: file.path,
          createdAt: now,
        ));
    backend.handler = (request, _) => switch (request.path) {
          '/v1/sync' => (200, page),
          '/v1/media/upload-url' => (
              200,
              {'media_id': 'photo-1', 'status': 'committed', 'upload_url': null},
            ),
          _ => throw StateError('unexpected ${request.path}'),
        };
    expect((await engine.run()).failure, isNull);
    final asked = backend.sent('POST', '/v1/media/upload-url').single.data as Map;
    expect(asked['id'], 'photo-1');
    expect(await store.watchPhotos().first, isEmpty);
    expect(file.existsSync(), isFalse);
  });

  test('only notifications that arrive after the first sync are announced', () async {
    Map<String, dynamic> note(String id) => {
          'id': id,
          'kind': 'alert',
          'title': 'Low oxygen',
          'body': '',
          'read_at': null,
          'created_at': '2026-12-22T08:00:00Z',
        };
    page = emptyPage({
      'notifications': [note('n1')],
    });
    expect((await engine.run()).newNotifications, isEmpty);
    page = emptyPage({
      'notifications': [note('n1'), note('n2')],
    });
    expect((await engine.run()).newNotifications.map((n) => n.id), ['n2']);
    expect((await engine.run()).newNotifications, isEmpty);
  });

  test('an entry saved during a sync goes out in the same run', () async {
    var added = false;
    backend.handler = (request, body) {
      if (request.path != '/v1/sync') return onWrite(request, body! as Map<String, dynamic>);
      if (!added) {
        added = true;
        addReading().then((_) => engine.run());
      }
      return (200, page);
    };
    await engine.run();
    await engine.run();
    expect(backend.sent('POST', '/v1/logs'), hasLength(1));
    expect(await db.outboxItems(), isEmpty);
  });

  test('signing out removes farm data but keeps what was not sent', () async {
    page = emptyPage({
      'ponds': [pondSummary('p1')],
    });
    await engine.run();
    await addReading();
    await db.forgetSyncedData();
    expect(await store.watchPonds().first, isEmpty);
    expect(await logs(), hasLength(1));
    expect(await db.outboxItems(), hasLength(1));
    expect(jsonDecode((await db.outboxItems()).single.body), containsPair('pond_id', 'p1'));
  });

  test('a cached "good" becomes unknown once its readings are old', () {
    PondSummary at(String status) =>
        PondSummary.fromJson(pondSummary('p', status: status, lastReadingAt: now));
    final later = now.add(const Duration(hours: 5));
    expect(at('good').statusAt(now), PondStatus.good);
    expect(at('good').statusAt(later), PondStatus.unknown);
    expect(at('watch').statusAt(later), PondStatus.unknown);
    expect(at('critical').statusAt(later), PondStatus.critical);
    expect(at('something-new').statusAt(now), PondStatus.unknown);

    // A later reading of something else does not make old oxygen current.
    final json = pondSummary('p', lastReadingAt: now)
      ..['last_reading_at'] = later.toIso8601String();
    expect(PondSummary.fromJson(json).statusAt(later), PondStatus.unknown);
  });
}
