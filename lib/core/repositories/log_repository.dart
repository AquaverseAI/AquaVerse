import '../network/network_failure.dart';
import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../database/database.dart';
import '../models/models.dart';
import '../network/api_client.dart';
import '../providers/providers.dart';
import '../sync/outbox_processor.dart';

class LogRepository {
  final AppDatabase db;
  final ApiClient api;

  final OutboxProcessor outbox;

  LogRepository(this.db, this.api, {OutboxProcessor? outbox})
    : outbox = outbox ?? OutboxProcessor(db: db, api: api);

  Future<void> syncLogs([String? pondId]) async {
    final seen = <String>{};
    String? cursor;
    do {
      final response = await api.getLogs(pondId, cursor, 100);
      for (final log in response.logList) {
        await db.insertLog(
          LogsTableCompanion(
            id: Value(log.id),
            pondId: Value(log.pondId),
            loggedAt: Value(log.loggedAt),
            feedGivenKg: Value(log.feedGivenKg),
            mortalityCount: Value(log.mortalityCount),
            feedTray: Value(log.feedTray?.index),
            waterColor: Value(log.waterColor?.index),
            ph: Value(log.ph),
            dissolvedOxygen: Value(log.dissolvedOxygen),
            temperature: Value(log.temperature),
            salinity: Value(log.salinity),
            photoUrlsJson: Value(jsonEncode(log.photoUrls)),
            syncStatus: Value(SyncStatus.synced.index),
            notes: Value(log.notes),
          ),
        );
      }
      cursor = response.nextCursor;
      if (cursor != null && !seen.add(cursor)) {
        throw const FormatException('Repeated log cursor');
      }
    } while (cursor != null);
  }

  Future<List<PondLog>> getLogsForPond(String pondId) async {
    try {
      await syncLogs(pondId);
    } catch (error) {
      if (!isTransportFailure(error)) rethrow;
      if ((await db.getLogsForPond(pondId)).isEmpty &&
          (await db.getLocalLogsForPond(pondId)).isEmpty) {
        rethrow;
      }
    }

    // Fetch server logs + local pending logs
    final serverLogs = await db.getLogsForPond(pondId);
    final localLogs = await db.getLocalLogsForPond(pondId);

    // Map local logs
    final localPondLogs = localLogs.map(
      (d) => PondLog(
        id: d.clientLogId,
        clientLogId: d.clientLogId,
        pondId: d.pondId,
        loggedAt: d.loggedAt,
        feedGivenKg: d.feedGivenKg,
        mortalityCount: d.mortalityCount,
        feedTray: d.feedTray != null
            ? FeedTrayStatus.values[d.feedTray!]
            : null,
        waterColor: d.waterColor != null
            ? WaterAppearance.values[d.waterColor!]
            : null,
        ph: d.ph,
        dissolvedOxygen: d.dissolvedOxygen,
        temperature: d.temperature,
        salinity: d.salinity,
        photoUrls: List<String>.from(jsonDecode(d.photoUrlsJson)),
        syncStatus: SyncStatus.values[d.syncStatus],
        notes: d.notes,
      ),
    );

    final serverPondLogs = serverLogs.map(
      (d) => PondLog(
        id: d.id,
        pondId: d.pondId,
        loggedAt: d.loggedAt,
        feedGivenKg: d.feedGivenKg,
        mortalityCount: d.mortalityCount,
        feedTray: d.feedTray != null
            ? FeedTrayStatus.values[d.feedTray!]
            : null,
        waterColor: d.waterColor != null
            ? WaterAppearance.values[d.waterColor!]
            : null,
        ph: d.ph,
        dissolvedOxygen: d.dissolvedOxygen,
        temperature: d.temperature,
        salinity: d.salinity,
        photoUrls: List<String>.from(jsonDecode(d.photoUrlsJson)),
        syncStatus: SyncStatus.values[d.syncStatus],
        notes: d.notes,
      ),
    );

    // Combine avoiding duplicate IDs
    final seenIds = <String>{};
    final combined = <PondLog>[];
    for (final l in [...localPondLogs, ...serverPondLogs]) {
      if (seenIds.add(l.clientLogId ?? l.id)) {
        combined.add(l);
      }
    }
    combined.sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
    return combined;
  }

  Future<void> addLog(
    PondLog log, {
    Future<void> Function()? queueAttachments,
  }) async {
    final clientLogId = log.clientLogId ?? log.id;
    final now = DateTime.now();

    await db.transaction(() async {
      // 1. Save to LocalLogsTable (Drift)
      await db.insertLocalLog(
        LocalLogsTableCompanion(
          clientLogId: Value(clientLogId),
          pondId: Value(log.pondId),
          loggedAt: Value(log.loggedAt),
          feedGivenKg: Value(log.feedGivenKg),
          mortalityCount: Value(log.mortalityCount),
          feedTray: Value(log.feedTray?.index),
          waterColor: Value(log.waterColor?.index),
          ph: Value(log.ph),
          dissolvedOxygen: Value(log.dissolvedOxygen),
          temperature: Value(log.temperature),
          salinity: Value(log.salinity),
          photoUrlsJson: Value(jsonEncode(log.photoUrls)),
          syncStatus: Value(SyncStatus.pending.index),
          notes: Value(log.notes),
          createdAt: Value(now),
        ),
      );

      // Also mirror to legacy LogsTable
      await db.insertLog(
        LogsTableCompanion(
          id: Value(clientLogId),
          pondId: Value(log.pondId),
          loggedAt: Value(log.loggedAt),
          feedGivenKg: Value(log.feedGivenKg),
          mortalityCount: Value(log.mortalityCount),
          feedTray: Value(log.feedTray?.index),
          waterColor: Value(log.waterColor?.index),
          ph: Value(log.ph),
          dissolvedOxygen: Value(log.dissolvedOxygen),
          temperature: Value(log.temperature),
          salinity: Value(log.salinity),
          photoUrlsJson: Value(jsonEncode(log.photoUrls)),
          syncStatus: Value(SyncStatus.pending.index),
          notes: Value(log.notes),
        ),
      );

      // 2. Queue into persistent OutboxTable
      final isoTimestamp = log.loggedAt.toUtc().toIso8601String();
      final tempVal = log.temperatureC ?? log.temperature;
      final doVal = log.dissolvedOxygenMgl ?? log.dissolvedOxygen;
      final salVal = log.salinityPpt ?? log.salinity;

      final payload = {
        'client_log_id': clientLogId,
        'pond_id': log.pondId,
        'recorded_at': isoTimestamp,
        'logged_at': isoTimestamp,
        'feed_given_kg': ?log.feedGivenKg,
        'mortality_count': ?log.mortalityCount,
        'feed_tray': ?log.feedTray?.name,
        'water_color': ?log.waterColor?.name,
        'ph': ?log.ph,
        'dissolved_oxygen_mgl': ?doVal,
        'dissolved_oxygen': ?doVal,
        'temperature_c': ?tempVal,
        'temperature': ?tempVal,
        'salinity_ppt': ?salVal,
        'salinity': ?salVal,
        if (log.photoUrls.isNotEmpty) 'photo_urls': log.photoUrls,
        'notes': ?log.notes,
      };

      await db.insertOutboxItem(
        OutboxTableCompanion(
          id: Value(clientLogId),
          clientLogId: Value(clientLogId),
          entityType: const Value('log'),
          payloadJson: Value(jsonEncode(payload)),
          status: const Value('pending'),
          createdAt: Value(now),
        ),
      );

      await queueAttachments?.call();
    });
    // Local persistence must complete before attempting network sync.
    await pushPendingLogs();
  }

  Future<void> pushPendingLogs() => outbox.syncOutbox();
}

final logRepositoryProvider = Provider<LogRepository>((ref) {
  final db = ref.watch(databaseProvider);
  final api = ref.watch(apiClientProvider);
  return LogRepository(db, api, outbox: ref.watch(outboxProcessorProvider));
});
