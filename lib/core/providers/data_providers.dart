import '../network/network_failure.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../database/database.dart';
import '../models/models.dart';
import '../repositories/pond_repository.dart';
import '../repositories/log_repository.dart';
import '../repositories/alert_repository.dart';
import '../repositories/data_quality_repository.dart';
import '../repositories/sensor_repository.dart';
import '../providers/providers.dart';

final currentPondIdProvider = StateProvider<String>(
  (ref) => ref.watch(allPondsProvider).valueOrNull?.firstOrNull?.id ?? '',
);

final allPondsProvider = FutureProvider<List<Pond>>(
  (ref) => ref.watch(pondRepositoryProvider).getPonds(),
);

final currentPondProvider = FutureProvider<Pond>((ref) async {
  final pondId = ref.watch(currentPondIdProvider);
  final pond = await ref.watch(pondRepositoryProvider).getPondById(pondId);
  if (pond == null) throw StateError('No verified pond data available');
  return pond;
});

final meProvider = FutureProvider<User?>((ref) async {
  final api = ref.watch(apiClientProvider);
  final db = ref.watch(databaseProvider);
  try {
    final user = await api.getMe().timeout(const Duration(seconds: 4));
    await db.upsertCachedUser(
      CachedUsersTableCompanion(
        id: Value(user.id),
        name: Value(user.name),
        phone: const Value(null),
        role: Value(user.role),
        district: Value(user.district),
        preferredLanguage: const Value('ta'),
        syncedAt: Value(DateTime.now()),
      ),
    );
    return user;
  } catch (error) {
    if (!isTransportFailure(error)) rethrow;
    final cached = await db.getCachedUser();
    if (cached != null) {
      return User(
        sub: cached.id,
        role: cached.role,
        name: cached.name,
        district: cached.district,
      );
    }
    rethrow;
  }
});

final pondRiskProvider = FutureProvider<PondRisk>((ref) async {
  final repo = ref.watch(pondRepositoryProvider);
  final pondId = ref.watch(currentPondIdProvider);
  return await repo.getPondRisk(pondId);
});

final dataQualityProvider = FutureProvider<DataQualitySignal>((ref) async {
  final repo = ref.watch(dataQualityRepositoryProvider);
  return await repo.getDataQuality();
});

final pondEventsProvider = FutureProvider<List<PondEvent>>((ref) async {
  final repo = ref.watch(pondRepositoryProvider);
  final pondId = ref.watch(currentPondIdProvider);
  return await repo.getPondEvents(pondId);
});

final advisoriesProvider = FutureProvider<List<Recommendation>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getAdvisories();
  return res.advisoryList;
});

// Legacy alias for compatibility
final recommendationsProvider = advisoriesProvider;

final alertsListProvider = FutureProvider<List<AlertItem>>((ref) async {
  final repo = ref.watch(alertRepositoryProvider);
  return repo.getAlerts();
});

final pondLogsProvider = FutureProvider<List<PondLog>>((ref) async {
  final repo = ref.watch(logRepositoryProvider);
  final pondId = ref.watch(currentPondIdProvider);
  if (pondId.isEmpty) return [];
  return repo.getLogsForPond(pondId);
});

// ── Application & Notification Settings Providers ───────────────────────────
final pushNotifProvider = StateProvider<bool>((ref) => true);
final alertPrefProvider = StateProvider<bool>((ref) => true);
final selectedUnitProvider = StateProvider<String>((ref) => 'metric');

// ── Sensor Telemetry & Forecast Providers ────────────────────────────────────
final liveTelemetryProvider = FutureProvider.family<PondTimeseriesOut, String>((
  ref,
  pondId,
) async {
  final repo = ref.watch(sensorRepositoryProvider);
  return await repo.getTelemetry(pondId: pondId);
});

final doForecastProvider = FutureProvider.family<DOForecast, String>((
  ref,
  pondId,
) async {
  final api = ref.watch(apiClientProvider);
  return await api.getDOForecast(pondId);
});
