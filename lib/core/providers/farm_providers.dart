import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/farm_store.dart';
import '../database/database.dart';
import '../models/models.dart';
import '../sync/sync_controller.dart';
import 'providers.dart';

/// Ticks so that "2 hours ago", and whether a reading still describes the
/// present, stay true while a screen is left open.
final clockProvider = StreamProvider.autoDispose<DateTime>((ref) async* {
  yield DateTime.now();
  yield* Stream.periodic(const Duration(minutes: 1), (_) => DateTime.now());
});

final _storedPondsProvider = StreamProvider.autoDispose<List<Entry<PondSummary>>>(
  (ref) => ref.watch(farmStoreProvider).watchPonds(),
);

final _recentReadingsProvider = StreamProvider.autoDispose<List<PondLog>>(
  (ref) => ref.watch(farmStoreProvider).watchRecentReadings(),
);

final pondsProvider = Provider.autoDispose<AsyncValue<List<Entry<PondSummary>>>>((ref) {
  final readings = ref.watch(_recentReadingsProvider).valueOrNull ?? const [];
  final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
  return ref.watch(_storedPondsProvider).whenData((ponds) => [
        for (final p in ponds) Entry(withNewerReadings(p.value, readings, now), p.id, p.state),
      ]);
});

/// Most urgent first, judged by the current time.
final sortedPondsProvider = Provider.autoDispose<AsyncValue<List<Entry<PondSummary>>>>((ref) {
  final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
  return ref.watch(pondsProvider).whenData((ponds) => [...ponds]..sort((a, b) {
        final byStatus =
            a.value.statusAt(now).index.compareTo(b.value.statusAt(now).index);
        return byStatus != 0 ? byStatus : a.value.pond.name.compareTo(b.value.pond.name);
      }));
});

final pondProvider = Provider.autoDispose.family<AsyncValue<Entry<PondSummary>?>, String>(
  (ref, id) => ref
      .watch(pondsProvider)
      .whenData((ponds) => ponds.where((p) => p.value.pond.id == id).firstOrNull),
);

final pondLogsProvider = StreamProvider.autoDispose.family<List<Entry<PondLog>>, String>(
  (ref, id) => ref.watch(farmStoreProvider).watchLogs(id),
);

final pondFeedingProvider = StreamProvider.autoDispose.family<List<Entry<FeedingRecord>>, String>(
  (ref, id) => ref.watch(farmStoreProvider).watchFeeding(id),
);

final pondMortalityProvider =
    StreamProvider.autoDispose.family<List<Entry<MortalityRecord>>, String>(
  (ref, id) => ref.watch(farmStoreProvider).watchMortality(id),
);

/// The running crop: the server's, unless it was ended or started on this phone.
final pondCropProvider = Provider.autoDispose.family<Crop?, String>((ref, id) {
  final fromServer = ref.watch(pondProvider(id)).valueOrNull?.value.crop;
  final local = ref.watch(_localCropsProvider(id)).valueOrNull ?? const [];
  final ended = {for (final c in local) if (c.value.status != 'active') c.id};
  if (fromServer != null && !ended.contains(fromServer.id)) return fromServer;
  return local.where((c) => c.value.status == 'active').firstOrNull?.value;
});

final _localCropsProvider = StreamProvider.autoDispose.family<List<Entry<Crop>>, String>(
  (ref, id) => ref.watch(farmStoreProvider).watchCrops(id),
);

final alertsProvider = StreamProvider.autoDispose<List<Entry<PondAlert>>>(
  (ref) => ref.watch(farmStoreProvider).watchAlerts(),
);

final visitsProvider = StreamProvider.autoDispose<List<Entry<FieldVisit>>>(
  (ref) => ref.watch(farmStoreProvider).watchVisits(),
);

final interventionsProvider = StreamProvider.autoDispose<List<Entry<Intervention>>>(
  (ref) => ref.watch(farmStoreProvider).watchInterventions(),
);

final notificationsProvider = StreamProvider.autoDispose<List<Entry<AppNotification>>>(
  (ref) => ref.watch(farmStoreProvider).watchNotifications(),
);

final unreadCountProvider = Provider.autoDispose<int>((ref) =>
    (ref.watch(notificationsProvider).valueOrNull ?? const [])
        .where((n) => n.value.readAt == null)
        .length);

final advisoriesProvider = StreamProvider.autoDispose<List<Entry<Advisory>>>(
  (ref) => ref.watch(farmStoreProvider).watchAdvisories(),
);

final outboxProvider = StreamProvider.autoDispose<List<OutboxItem>>(
  (ref) => ref.watch(farmStoreProvider).watchOutbox(),
);

final photosProvider = StreamProvider.autoDispose<List<PhotoUpload>>(
  (ref) => ref.watch(farmStoreProvider).watchPhotos(),
);

/// The last answer, saved on this phone, at once; then the server's. Without a
/// connection the saved one stays, for no longer than [keepFor].
Stream<T> _savedFirst<T>(
  AppDatabase db,
  String key, {
  required Duration keepFor,
  required Future<T> Function() ask,
  required Object? Function(T) toJson,
  required T Function(Object?) fromJson,
}) async* {
  var shown = false;
  if (await db.getSetting(key) case final saved?) {
    final {'at': String at, 'answer': Object? answer} = jsonDecode(saved) as Map<String, dynamic>;
    if (DateTime.now().difference(DateTime.parse(at)) < keepFor) {
      yield fromJson(answer);
      shown = true;
    }
  }
  final T answer;
  try {
    answer = await ask();
  } on Object {
    if (shown) return;
    rethrow;
  }
  yield answer;
  await db.putSetting(
    key,
    jsonEncode({'at': DateTime.now().toUtc().toIso8601String(), 'answer': toJson(answer)}),
  );
}

/// An error when there is no answer: the forecast is only shown when it is real.
/// A saved one counts as long as a reading does.
final oxygenForecastProvider = StreamProvider.autoDispose.family<OxygenForecast, String>((ref, id) {
  // Ask again after each successful sync.
  ref.watch(syncProvider.select((s) => s.lastSyncAt));
  return _savedFirst(
    ref.watch(databaseProvider),
    'forecast:$id',
    keepFor: PondSummary.freshFor,
    ask: () => ref.read(apiClientProvider).getOxygenForecast(id),
    toJson: (forecast) => forecast.toJson(),
    fromJson: (json) => OxygenForecast.fromJson(json! as Map<String, dynamic>),
  );
});

final pondPhotosProvider = StreamProvider.autoDispose.family<List<PondPhoto>, String>((ref, id) {
  // New links and new photos after each successful sync.
  ref.watch(syncProvider.select((s) => s.lastSyncAt));
  return _savedFirst(
    ref.watch(databaseProvider),
    'photos:$id',
    keepFor: const Duration(days: 30),
    ask: () => ref.read(apiClientProvider).getPhotos(id),
    toJson: (photos) => [for (final photo in photos) photo.toJson()],
    fromJson: (json) => [
      for (final photo in json! as List) PondPhoto.fromJson(photo as Map<String, dynamic>),
    ],
  );
});
