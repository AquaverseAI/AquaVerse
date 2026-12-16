import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../database/database.dart';
import '../models/models.dart';
import '../network/api_client.dart';
import '../providers/providers.dart';
import 'dashboard_cache_repository.dart';

class PondRepository {
  final AppDatabase db;
  final ApiClient api;
  final DashboardCacheRepository cache;

  PondRepository(this.db, this.api, this.cache);

  PondsTableCompanion _cacheRow(Pond p) => PondsTableCompanion(
    id: Value(p.id),
    name: Value(p.name),
    farmerId: Value(p.ownerUserId.isEmpty ? p.farmerId : p.ownerUserId),
    location: Value(
      p.location ??
          [
            p.village,
            p.taluk,
            p.district,
          ].whereType<String>().where((v) => v.isNotEmpty).join(', '),
    ),
    areaSqM: Value(
      p.areaHectares == null ? p.areaSqM : p.areaHectares! * 10000,
    ),
    depthM: Value(p.depthMeters ?? p.depthM),
    linerType: Value(p.linerType),
    waterSource: Value(p.waterSource),
    stockingDate: Value(p.stockingDate),
    species: Value(p.species),
    status: Value(p.status.index),
    lastUpdated: Value(p.updatedAt ?? p.lastUpdated),
  );

  Pond _fromCache(PondsTableData d) => Pond(
    id: d.id,
    name: d.name,
    farmerId: d.farmerId,
    location: d.location,
    areaSqM: d.areaSqM,
    depthM: d.depthM,
    linerType: d.linerType,
    waterSource: d.waterSource,
    stockingDate: d.stockingDate,
    species: d.species,
    status: PondStatus.values[d.status],
    lastUpdated: d.lastUpdated,
  );

  bool _offline(DioException e) =>
      e.response == null &&
      const [
        DioExceptionType.connectionError,
        DioExceptionType.connectionTimeout,
        DioExceptionType.receiveTimeout,
        DioExceptionType.sendTimeout,
      ].contains(e.type);

  Future<void> syncPonds() async {
    final rows = <String, PondsTableCompanion>{};
    final seen = <String>{};
    String? cursor;
    do {
      final response = await api.getPonds(cursor, 100);
      for (final p in response.items) {
        rows[p.id] = _cacheRow(p);
      }
      cursor = response.nextCursor;
      if (cursor != null && !seen.add(cursor)) {
        throw const FormatException('Repeated pond cursor');
      }
    } while (cursor != null);
    await db.transaction(() async {
      await db.clearPonds();
      for (final row in rows.values) {
        await db.insertOrUpdatePond(row);
      }
    });
  }

  Future<List<Pond>> getPonds() async {
    try {
      await syncPonds();
    } on DioException catch (e) {
      if (!_offline(e) || (await db.getAllPonds()).isEmpty) rethrow;
    }
    return (await db.getAllPonds()).map(_fromCache).toList();
  }

  Future<Pond?> getPondById(String pondId) async {
    if (pondId.isEmpty) return null;
    try {
      final p = await api.getPondDetails(pondId);
      await db.insertOrUpdatePond(_cacheRow(p));
    } on DioException catch (e) {
      if (!_offline(e)) rethrow;
    }
    final d = await db.getPondById(pondId);
    return d == null ? null : _fromCache(d);
  }

  Future<PondRisk> getPondRisk(String pondId) async {
    final key = 'risk_$pondId';
    try {
      final raw = await api.getPondRisk(pondId);
      await cache.write(key, raw.toJson());
      return raw;
    } on DioException catch (error) {
      if (!_offline(error)) rethrow;
      final cached = await cache.read(key);
      if (cached != null) {
        try {
          final decoded = jsonDecode(cached.blob) as Map<String, dynamic>;
          return PondRisk.fromJson(decoded);
        } catch (_) {}
      }
      throw StateError('No verified risk data available');
    }
  }

  Future<List<PondEvent>> getPondEvents(String pondId) async {
    final key = 'events_$pondId';
    try {
      final response = await api.getPondEvents(pondId);
      final events = response.items;
      await cache.write(key, events.map((e) => e.toJson()).toList());
      return events;
    } on DioException catch (error) {
      if (!_offline(error)) rethrow;
      final cached = await cache.read(key);
      if (cached != null) {
        try {
          final decoded = jsonDecode(cached.blob);
          if (decoded is List) {
            return decoded
                .map((e) => PondEvent.fromJson(e as Map<String, dynamic>))
                .toList();
          }
        } catch (_) {}
      }
      rethrow;
    }
  }
}

final pondRepositoryProvider = Provider<PondRepository>((ref) {
  final db = ref.watch(databaseProvider);
  final api = ref.watch(apiClientProvider);
  final cache = ref.watch(dashboardCacheRepositoryProvider);
  return PondRepository(db, api, cache);
});
