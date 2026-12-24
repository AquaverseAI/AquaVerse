import 'package:aquaverse_farmer_app/core/models/models.dart';

import 'fake_backend.dart';

const farmer = UserProfile(
  sub: 'u1',
  role: 'farmer',
  name: 'Murugan Selvam',
  phone: '+919000000101',
  district: 'Nagapattinam',
  village: 'Vedaranyam',
  preferredLanguage: 'ta',
  profileComplete: true,
);

const officer = UserProfile(
  sub: 'u2',
  role: 'staff',
  name: 'Kavitha Raman',
  phone: '+919000000201',
  district: 'Nagapattinam',
  preferredLanguage: 'en',
  profileComplete: true,
);

String _ago(Duration d) => DateTime.now().subtract(d).toUtc().toIso8601String();
String _day(int daysAgo) =>
    DateTime.now().subtract(Duration(days: daysAgo)).toIso8601String().substring(0, 10);

Map<String, dynamic> _pond(
  String id,
  String name, {
  required String status,
  required String owner,
  double? oxygen,
  Duration age = const Duration(minutes: 20),
  String source = 'manual',
  String species = 'vannamei',
  bool crop = true,
}) =>
    {
      'pond': {
        'id': id,
        'name': name,
        'district': 'Nagapattinam',
        'village': 'Vedaranyam',
        'area_hectares': 0.8,
        'depth_meters': 1.5,
        'species': species,
      },
      'owner_name': owner,
      'owner_phone': owner.startsWith('Murugan') ? '+919000000101' : '+919000000102',
      'crop': crop
          ? {
              'id': 'c$id',
              'pond_id': id,
              'species': species,
              'stocking_date': _day(47),
              'status': 'active',
              'post_larvae_count': 240000,
            }
          : null,
      'status': status,
      'latest': {
        if (oxygen != null) ...{
          'dissolved_oxygen_mgl': {
            'value': oxygen,
            'recorded_at': _ago(age),
            'source': source,
          },
          'ph': {'value': 8.1, 'recorded_at': _ago(age), 'source': source},
          'temperature_c': {'value': 29.4, 'recorded_at': _ago(age), 'source': source},
        },
      },
      'last_reading_at': oxygen == null ? null : _ago(age),
      'is_stale': oxygen == null || age > const Duration(hours: 4),
      'has_simulated_data': source == 'simulated',
      'risk': {'score': 0.7, 'level': status == 'critical' ? 'high' : 'low'},
      'open_alerts': status == 'critical' ? 1 : 0,
      'feed_kg_7d': 182.5,
      'deaths_7d': 34,
    };

/// What a farmer gets: their one pond.
Map<String, dynamic> ownFarm([String id = '01']) {
  final all = farm();
  return {
    ...all,
    'ponds': [
      for (final p in all['ponds'] as List)
        if (((p as Map)['pond'] as Map)['id'] == id) p,
    ],
  };
}

/// The farms of a district, with one pond in trouble, one fine, one not measured for a day and
/// one never measured.
Map<String, dynamic> farm({bool simulated = false}) => emptyPage({
      'ponds': [
        _pond('02', 'North pond',
            status: 'good',
            owner: 'Murugan Selvam',
            oxygen: 5.8,
            source: simulated ? 'simulated' : 'sensor'),
        _pond('01', 'Canal side pond', status: 'critical', owner: 'Murugan Selvam', oxygen: 2.9),
        _pond('03', 'Tiger pond',
            status: 'good',
            owner: 'Lakshmi Narayanan',
            oxygen: 6.1,
            age: const Duration(hours: 26),
            species: 'monodon'),
        _pond('04', 'New pond', status: 'unknown', owner: 'Lakshmi Narayanan', crop: false),
      ],
      'logs': [
        for (var h = 0; h < 72; h += 3)
          {
            'id': 'l$h',
            'pond_id': '01',
            'recorded_at': _ago(Duration(hours: h, minutes: 20)),
            'dissolved_oxygen_mgl': h == 0 ? 2.9 : 5 + 1.8 * ((h % 24) - 12).abs() / 12 - 1.4,
            'ph': 8.0,
            'source': 'manual',
            if (h == 0) 'notes': 'Water looks dark green near the outlet',
          },
      ],
      'feeding': [
        {
          'id': 'f1',
          'pond_id': '01',
          'recorded_at': _ago(const Duration(hours: 2)),
          'quantity_kg': 22.5,
          'tray_status': 'partial',
          'source': 'manual',
        },
      ],
      'mortality': [
        {
          'id': 'm1',
          'pond_id': '01',
          'recorded_at': _ago(const Duration(hours: 5)),
          'count': 12,
          'signs': 'white spots on shell',
          'source': 'manual',
        },
      ],
      'alerts': [
        {
          'id': 'a1',
          'pond_id': '01',
          'pond_name': 'Canal side pond',
          'alert_type': 'low_dissolved_oxygen',
          'severity': 'critical',
          'title': 'Low oxygen',
          'message': 'Dissolved oxygen is below the limit.',
          'parameter': 'dissolved_oxygen_mgl',
          'measured_value': 2.9,
          'threshold_value': 4.0,
          'suppressed': false,
          'acked': false,
          'created_at': _ago(const Duration(minutes: 18)),
        },
        {
          'id': 'a2',
          'pond_id': '02',
          'pond_name': 'North pond',
          'alert_type': 'ph_out_of_range',
          'severity': 'medium',
          'title': 'pH',
          'message': 'pH is above the range.',
          'parameter': 'ph',
          'measured_value': 9.2,
          'threshold_value': 9.0,
          'suppressed': false,
          'acked': true,
          'created_at': _ago(const Duration(days: 2)),
        },
      ],
      'visits': [
        {
          'id': 'v1',
          'pond_id': '01',
          'status': 'planned',
          'scheduled_for': DateTime.now().toUtc().toIso8601String(),
          'purpose': 'Check aerators and take water samples',
          'updated_at': _ago(const Duration(days: 1)),
        },
        {
          'id': 'v2',
          'pond_id': '03',
          'status': 'planned',
          'scheduled_for': _ago(const Duration(days: 3)),
          'updated_at': _ago(const Duration(days: 5)),
        },
        {
          'id': 'v3',
          'pond_id': '02',
          'status': 'completed',
          'scheduled_for': _ago(const Duration(days: 9)),
          'completed_at': _ago(const Duration(days: 9)),
          'observations': 'Good colour, feed trays clean.',
          'recommendations': 'Keep the feeding plan.',
          'updated_at': _ago(const Duration(days: 9)),
        },
      ],
      'interventions': [
        {
          'id': 'i1',
          'pond_id': '01',
          'kind': 'aeration',
          'instructions': 'Run both aerators from 10 at night until sunrise.',
          'status': 'open',
          'due_at': DateTime.now().add(const Duration(hours: 6)).toUtc().toIso8601String(),
          'updated_at': _ago(const Duration(hours: 1)),
        },
      ],
      'notifications': [
        {
          'id': 'n1',
          'kind': 'alert',
          'severity': 'critical',
          'title': 'Low oxygen in Canal side pond',
          'body': 'Measured 2.9 mg/L. The limit is 4.0 mg/L.',
          'pond_id': '01',
          'created_at': _ago(const Duration(minutes: 18)),
        },
      ],
      'advisories': [
        {
          'id': 'd1',
          'title': 'Cloudy days ahead',
          'body': 'Reduce feed on cloudy days and run aerators longer at night.',
          'issued_at': _ago(const Duration(hours: 20)),
        },
      ],
    });
