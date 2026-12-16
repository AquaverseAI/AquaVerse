import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/models.dart';
import '../network/api_client.dart';
import '../providers/providers.dart';

/// Repository for real IoT sensor hardware ingest, telemetry streaming,
/// and live water-quality diagnostics.
class SensorRepository {
  final ApiClient _api;

  SensorRepository(this._api);

  /// Webhook / API push for IoT sensor unit hardware (probes, buoys, telemetry boxes).
  /// Ingests raw telemetry directly to `/v1/ingest/sensor/{pond_id}`.
  /// Automatically triggers threshold alert rules and feeds the M2 risk engine on the server.
  Future<Map<String, dynamic>> pushSensorReading({
    required String pondId,
    required double waterTemperature,
    required double ph,
    required double turbidity,
    double? dissolvedOxygen,
    double? salinity,
    required double airTemperature,
    required double humidity,
    String? deviceKey,
  }) async {
    final payload = <String, dynamic>{
      'water_temperature': waterTemperature,
      'ph': ph,
      'turbidity': turbidity,
      'air_temperature': airTemperature,
      'humidity': humidity,
      'dissolved_oxygen': ?dissolvedOxygen,
      'salinity': ?salinity,
    };

    return await _api.ingestSensorReading(pondId, payload, deviceKey);
  }

  /// Retrieves timeseries telemetry for sensor parameters (DO, pH, temp, salinity)
  Future<PondTimeseriesOut> getTelemetry({
    required String pondId,
    String? parameter,
    String? fromTs,
    String? toTs,
  }) async {
    return await _api.getTimeseries(pondId, parameter, fromTs, toTs);
  }
}

final sensorRepositoryProvider = Provider<SensorRepository>((ref) {
  final api = ref.watch(apiClientProvider);
  return SensorRepository(api);
});
