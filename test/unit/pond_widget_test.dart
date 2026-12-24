import 'package:aquaverse_farmer_app/core/models/models.dart';
import 'package:aquaverse_farmer_app/core/widget/pond_widget.dart';
import 'package:aquaverse_farmer_app/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

final now = DateTime(2026, 12, 24, 9);

PondSummary pond({
  String name = 'Canal pond',
  String status = 'good',
  double? oxygen = 5.8,
  Duration age = const Duration(minutes: 10),
  String source = 'sensor',
}) {
  Map<String, Object> reading(double value) => {
        'value': value,
        'recorded_at': now.subtract(age).toUtc().toIso8601String(),
        'source': source,
      };
  return PondSummary.fromJson({
    'pond': {'id': name, 'name': name, 'district': 'Nagapattinam', 'species': 'vannamei'},
    'status': status,
    'latest': {
      if (oxygen != null) ...{'dissolved_oxygen_mgl': reading(oxygen), 'ph': reading(8.1)},
    },
    'is_stale': oxygen == null || age > const Duration(hours: 4),
    'has_simulated_data': source == 'simulated',
    'risk': <String, Object>{},
    'open_alerts': 0,
  });
}

void main() {
  setUpAll(initializeDateFormatting);
  final l = lookupAppLocalizations(const Locale('en'));
  Map<String, Object?> content(List<PondSummary> ponds) => pondWidgetContent(ponds, l, now);

  test('a good pond stops being good once its reading is four hours old', () {
    final shown = content([pond()]);
    expect(shown['value'], '5.8 mg/L');
    expect((shown['now']! as Map)['label'], 'Good');
    expect((shown['later']! as Map)['label'], 'Not known');
    expect(shown['freshUntil'], now.add(const Duration(hours: 3, minutes: 50)).millisecondsSinceEpoch);
    expect(shown['readingsUntil'], shown['freshUntil']);
  });

  test('a warning stays until the server clears it', () {
    final shown = content([pond(status: 'critical', oxygen: 1.2)]);
    expect((shown['now']! as Map)['status'], 'critical');
    expect((shown['later']! as Map)['status'], 'critical');
  });

  test('low oxygen says what to do in few words', () {
    final shown = content([pond(status: 'watch', oxygen: 3.5)]);
    expect((shown['now']! as Map)['line'], 'Below 4 mg/L. Run the aerators; do not feed.');
  });

  test('old readings are not shown as the present', () {
    final shown = content([pond(age: const Duration(hours: 6))]);
    expect((shown['now']! as Map)['status'], 'unknown');
    expect(shown, isNot(contains('readings')));
  });

  test('demo data is named as such, with the time it is from', () {
    final detail = content([pond(source: 'simulated')])['detail']! as String;
    expect(detail, contains('simulated'));
    expect(detail, contains('24 Dec'));
    expect(detail, contains('8:50'));
  });

  test('a pond without readings shows no number', () {
    final shown = content([pond(status: 'unknown', oxygen: null)]);
    expect(shown, isNot(contains('value')));
    expect((shown['now']! as Map)['line'], l.statusUnknownLine);
  });

  test('an officer sees the pond that needs them most', () {
    final shown = content([pond(name: 'A'), pond(name: 'B', status: 'critical'), pond(name: 'C')]);
    expect(shown['name'], 'B');
  });

  test('nothing of a farm is left without a pond', () {
    expect(content([]), {'title': l.widgetName, 'message': l.widgetEmpty});
  });

  test('every language can be written', () {
    for (final locale in AppLocalizations.supportedLocales) {
      expect(pondWidgetContent([pond()], lookupAppLocalizations(locale), now)['detail'], isNotEmpty);
    }
  });
}
