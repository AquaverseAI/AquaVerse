@Tags(['live'])
library;

import 'dart:io';
import 'dart:math';

import 'package:aquaverse_farmer_app/core/data/farm_store.dart';
import 'package:aquaverse_farmer_app/core/database/database.dart';
import 'package:aquaverse_farmer_app/core/models/models.dart';
import 'package:aquaverse_farmer_app/core/network/api_failure.dart';
import 'package:aquaverse_farmer_app/core/providers/providers.dart';
import 'package:aquaverse_farmer_app/core/providers/shared_preferences_provider.dart';
import 'package:aquaverse_farmer_app/core/session/session.dart';
import 'package:aquaverse_farmer_app/core/sync/sync_controller.dart';
import 'package:dio/dio.dart' show Options;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:uuid/uuid.dart';

/// Runs the app's real client, interceptors, session and sync engine against a
/// running, seeded demo backend:
///
///     flutter test test/live --run-skipped --dart-define=API_BASE_URL=http://127.0.0.1:8000
const _baseUrl = String.fromEnvironment('API_BASE_URL');
const farmerPhone = '+919000000101';
const otherFarmerPhone = '+919000000102';
const officerPhone = '+919000000201';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final skip = _baseUrl.isEmpty ? 'needs --dart-define=API_BASE_URL' : null;

  late ProviderContainer app;
  late AppDatabase db;
  late Directory folder;

  setUp(() async {
    HttpOverrides.global = null;
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    folder = await Directory.systemTemp.createTemp('live');
    db = AppDatabase.forTesting(NativeDatabase(File('${folder.path}/farm.sqlite')));
    app = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
      databaseProvider.overrideWithValue(db),
      legacyDatabaseProvider.overrideWithValue(() async => File('${folder.path}/aquaverse.sqlite')),
    ]);
  });
  tearDown(() async {
    // A sync can start the next one (entries of the earlier version, the language),
    // so wait until none has run for a second.
    for (var idle = 0; idle < 10; idle++) {
      if (app.exists(syncProvider) && app.read(syncProvider).running) idle = 0;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    app.dispose();
    await db.close();
    await folder.delete(recursive: true);
  });

  SessionController session() => app.read(sessionProvider.notifier);

  Future<void> signIn(String phone) async {
    final sent = await session().requestCode(phone);
    await session().verifyCode(
      requestId: sent.requestId,
      phone: phone,
      code: sent.devOtp!,
      language: 'ta',
    );
  }

  /// A farmer has one pond, so adding one needs somebody new. Their district is
  /// not the demo's, to stay out of the demo officer's lists.
  Future<void> signInAsNewFarmer() async {
    await signIn('+9190001${Random().nextInt(100000).toString().padLeft(5, '0')}');
    await session().updateProfile({'name': 'Live test', 'district': 'Live test'});
  }

  Future<void> sync() async {
    final outcome = await app.read(syncEngineProvider).run();
    expect(outcome.failure, isNull, reason: '${outcome.failure}');
  }

  Future<List<Entry<PondSummary>>> ponds() => app.read(farmStoreProvider).watchPonds().first;

  test('farmer: sign in, record offline, sync, ask, sign out', () async {
    await session().restore();
    expect(app.read(sessionProvider).stage, SessionStage.firstLaunch);

    await signIn(farmerPhone);
    expect(app.read(sessionProvider).role, UserRole.farmer);
    await sync();
    final farm = await ponds();
    expect(farm.single.value.hasSimulatedData, isTrue);

    final pond = farm.single.value.pond;
    final store = app.read(farmStoreProvider);
    await store.addReading(
      pondId: pond.id,
      at: DateTime.now(),
      values: {'dissolved_oxygen_mgl': 5.4, 'ph': 7.9},
      notes: 'live test',
    );
    await store.addFeeding(pondId: pond.id, at: DateTime.now(), quantityKg: 1, trayStatus: 'empty');
    await store.addMortality(pondId: pond.id, at: DateTime.now(), count: 0);
    await sync();
    expect(await db.outboxItems(), isEmpty);
    final mine = (await store.watchLogs(pond.id).first)
        .where((l) => l.value.notes == 'live test')
        .first;
    expect(mine.state, SyncState.synced);
    expect(mine.value.dissolvedOxygenMgl, 5.4);

    final api = app.read(apiClientProvider);
    final answer = await api.chat(
      {'pond_id': pond.id, 'message': 'oxygen', 'language': 'en', 'history': <Object>[]},
      Options(),
    );
    expect(answer.answer, contains('5.4 mg/L'));
    expect((await api.getOxygenForecast(pond.id)).points, isNotEmpty);

    // A new start of the app restores the session without a code.
    app.invalidate(sessionProvider);
    await session().restore();
    expect(app.read(sessionProvider).isSignedIn, isTrue);

    final refreshToken = (await app.read(tokenStorageProvider).read())!.refreshToken;
    await app.read(signOutProvider)();
    expect(app.read(sessionProvider).stage, SessionStage.signedOut);
    expect(await ponds(), isEmpty);
    await expectLater(
      app.read(dioProvider).post<void>(
            '/v1/auth/token/refresh',
            data: {'refresh_token': refreshToken},
          ),
      throwsA(isA<Exception>()),
    );
  }, skip: skip);

  test('an invalid access token is refreshed without the person noticing', () async {
    await signIn(farmerPhone);
    final storage = app.read(tokenStorageProvider);
    final before = (await storage.read())!;
    await storage.saveTokens(SessionTokens(
      accessToken: 'expired',
      refreshToken: before.refreshToken,
      expiresIn: 0,
      role: 'farmer',
    ));
    await sync();
    final after = (await storage.read())!;
    expect(after.accessToken, isNot('expired'));
    expect(after.refreshToken, isNot(before.refreshToken));
    expect(app.read(sessionProvider).isSignedIn, isTrue);
  }, skip: skip);

  test('a farmer cannot write to another farm', () async {
    await signIn(farmerPhone);
    await sync();
    final foreign = (await ponds()).first.value.pond.id;
    await app.read(signOutProvider)();

    await signIn(otherFarmerPhone);
    await app.read(farmStoreProvider).addReading(
      pondId: foreign,
      at: DateTime.now(),
      values: {'ph': 7},
    );
    await app.read(syncEngineProvider).run();
    final refused = (await db.outboxItems()).single;
    expect(refused.rejected, isTrue);
  }, skip: skip);

  test('farmer: new pond, crop from start to harvest, alert feedback', () async {
    await signInAsNewFarmer();
    final store = app.read(farmStoreProvider);
    final id = await store.createPond(name: 'Live test pond', district: 'Live test');
    await store.startCrop(pondId: id, species: 'vannamei', stockingDate: DateTime.now());
    await sync();
    expect(await db.outboxItems(), isEmpty);
    final serverPond =
        (await ponds()).firstWhere((p) => p.value.pond.id == id).value;
    expect(serverPond.crop?.status, 'active');

    await store.finishCrop(serverPond.crop!);
    await sync();
    expect(await db.outboxItems(), isEmpty);
    final after =
        (await ponds()).firstWhere((p) => p.value.pond.id == serverPond.pond.id).value;
    expect(after.crop, isNull);

    await app.read(signOutProvider)();
    await signIn(farmerPhone);
    await sync();
    final alert = (await store.watchAlerts().first).first;
    await store.rateAlert(alert.id, wasRight: true);
    await sync();
    expect(await db.outboxItems(), isEmpty);
    final rated = (await store.watchAlerts().first).firstWhere((a) => a.id == alert.id);
    expect(rated.state, SyncState.synced);
    expect(rated.value.feedbackUseful, isTrue);
  }, skip: skip);

  test('farmer: the server accepts what the earlier version saved', () async {
    await signInAsNewFarmer();
    final pond = const Uuid().v4();
    await app.read(dioProvider).post<void>(
      '/v1/ponds',
      data: {'id': pond, 'name': 'Live test pond'},
    );
    final old = await File('test/fixtures/legacy_v4.sqlite')
        .copy('${folder.path}/aquaverse.sqlite');
    final legacy = sqlite3.open(old.path)
      ..execute("UPDATE local_logs_table SET pond_id = '$pond', client_log_id = '$pond-' || client_log_id")
      ..execute("UPDATE logs_table SET pond_id = '$pond', id = '$pond-' || id");
    legacy.close();

    app.listen(syncProvider, (_, _) {}, fireImmediately: true); // As the open app does.
    final store = app.read(farmStoreProvider);
    for (var i = 0; i < 100 && (old.existsSync() || (await db.outboxItems()).isNotEmpty); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    expect(await db.outboxItems(), isEmpty);
    final feeding = await store.watchFeeding(pond).first;
    final deaths = await store.watchMortality(pond).first;
    final logs = await store.watchLogs(pond).first;
    expect([for (final f in feeding) f.value.quantityKg]..sort(), [8.0, 12.5]);
    expect(deaths.single.value.count, 3);
    expect(logs.map((l) => l.state).toSet(), {SyncState.synced});
    expect(logs.map((l) => l.value.recordedAt.toUtc()).toSet(), {DateTime.utc(2026, 12, 20, 6)});
    await sync();
  }, skip: skip);

  test('officer: overview, visit from plan to completion, intervention', () async {
    await signIn(officerPhone);
    expect(app.read(sessionProvider).role, UserRole.officer);
    await sync();
    final overview =
        await app.read(dioProvider).get<Map<String, dynamic>>('/v1/officer/overview');
    expect(overview.data!['ponds'], (await ponds()).length);

    final store = app.read(farmStoreProvider);
    final pond = (await ponds()).first.value.pond.id;
    final id = await store.planVisit(pondId: pond, at: DateTime.now(), purpose: 'live test');
    final planned = (await store.watchVisits().first).firstWhere((v) => v.id == id).value;
    await store.completeVisit(planned, observations: 'Water is green');
    await store.createIntervention(pondId: pond, kind: 'aeration', instructions: 'live test');
    await sync();
    final visit = (await store.watchVisits().first).firstWhere((v) => v.id == id);
    expect((visit.value.status, visit.state), ('completed', SyncState.synced));
    expect(await db.outboxItems(), isEmpty);
  }, skip: skip);

  test('a wrong code does not sign in', () async {
    final sent = await session().requestCode('+919000000199');
    await expectLater(
      session().verifyCode(
        requestId: sent.requestId,
        phone: '+919000000199',
        code: sent.devOtp == '000000' ? '111111' : '000000',
        language: 'ta',
      ),
      throwsA(isA<ApiFailure>()),
    );
    expect(app.read(sessionProvider).isSignedIn, isFalse);
    expect(await app.read(tokenStorageProvider).read(), isNull);
  }, skip: skip);
}
