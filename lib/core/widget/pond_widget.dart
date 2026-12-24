import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../../shared/format.dart';
import '../data/farm_store.dart';
import '../data/parameters.dart';
import '../database/database.dart';
import '../models/models.dart';

/// What the home-screen widget shows, in words, for PondWidgetProvider.kt to
/// draw. The widget is redrawn by Android while the app is closed, so it also
/// gets what to show once the readings no longer describe the present.
Map<String, Object?> pondWidgetContent(
  Iterable<PondSummary> ponds,
  AppLocalizations l,
  DateTime now,
) {
  if (ponds.isEmpty) return _empty(l);
  // A farmer has one pond. An officer sees the one that needs them most.
  final summary = ponds.reduce(
    (a, b) => b.statusAt(now).index < a.statusAt(now).index ? b : a,
  );
  final oxygen = summary.latest[Parameter.oxygen.key];
  final readings = [
    for (final p in const [Parameter.ph, Parameter.temperature, Parameter.ammonia])
      if (summary.latest[p.key] case final r?)
        if (now.difference(r.recordedAt) <= PondSummary.freshFor) (p, r),
  ];
  Map<String, String> view(DateTime at) {
    final status = summary.statusAt(at);
    return {
      'status': status.name,
      'label': l.status(status),
      'line': l.pondLine(summary, at, short: true),
    };
  }

  int endOf(DateTime recordedAt) => recordedAt.add(PondSummary.freshFor).millisecondsSinceEpoch;
  String time(DateTime at) {
    final local = at.toLocal();
    // A fixed order: the app and the background check load different patterns.
    return '${DateFormat('d MMM', l.localeName).format(local)}, '
        '${DateFormat.jm(l.localeName).format(local)}';
  }

  return {
    'name': summary.pond.name,
    'now': view(now),
    if (oxygen != null) ...{
      'value': Parameter.oxygen.format(oxygen.value),
      // The source is part of it, so that demo data never looks measured.
      'detail': '${l.oxygen}, ${time(oxygen.recordedAt)}, ${l.source(oxygen.source)}',
      'freshUntil': endOf(oxygen.recordedAt),
      'later': view(oxygen.recordedAt.add(PondSummary.freshFor + const Duration(seconds: 1))),
    },
    if (readings.isNotEmpty) ...{
      'readings': [
        for (final (p, r) in readings) {
            'label': p == Parameter.temperature ? l.widgetTemperature : p.label(l),
            'value': p.format(r.value),
          },
      ],
      'readingsUntil': readings.map((r) => endOf(r.$2.recordedAt)).reduce((a, b) => a < b ? a : b),
    },
  };
}

Map<String, Object?> _empty(AppLocalizations l) => {'title': l.widgetName, 'message': l.widgetEmpty};

/// The pond on the phone's home screen. Android only: iOS needs an extension
/// built in Xcode.
class PondWidget {
  const PondWidget();

  /// The class keeps this name in the demo app, whose package differs.
  static const _provider = 'com.aquaverse.aquaverse_farmer_app.PondWidgetProvider';

  static bool get _isSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> show(AppDatabase db, String language) async {
    if (!_isSupported) return;
    final store = FarmStore(db, onQueued: () {});
    final now = DateTime.now();
    final readings = await store.watchRecentReadings().first;
    final ponds = [
      for (final p in await store.watchPonds().first) withNewerReadings(p.value, readings, now),
    ];
    // The background check runs without the app that would load these.
    await initializeDateFormatting();
    await _draw(pondWidgetContent(ponds, lookupAppLocalizations(Locale(language)), now));
  }

  /// Nobody is signed in: the farm must not stay on the home screen.
  Future<void> clear(String language) async {
    if (!_isSupported) return;
    await _draw(_empty(lookupAppLocalizations(Locale(language))));
  }

  Future<void> _draw(Map<String, Object?> content) async {
    await HomeWidget.saveWidgetData<String>('pond', jsonEncode(content));
    await HomeWidget.updateWidget(qualifiedAndroidName: _provider);
  }

  Future<bool> canAdd() async =>
      _isSupported && (await HomeWidget.isRequestPinWidgetSupported() ?? false);

  /// Android asks the person to confirm.
  Future<void> add() => HomeWidget.requestPinWidget(qualifiedAndroidName: _provider);
}

final pondWidgetProvider = Provider<PondWidget>((_) => const PondWidget());

/// Whether the phone's battery saver may hold back the background check.
class BatteryLimits {
  const BatteryLimits();

  static const _channel = MethodChannel('aquaverse/battery');

  /// Null where this does not apply.
  Future<bool?> areOn() async =>
      PondWidget._isSupported ? await _channel.invokeMethod<bool>('limited') : null;

  /// Opens the phone's own settings page of this app.
  Future<void> openSettings() => _channel.invokeMethod<void>('open');
}

final batteryLimitsProvider = Provider<BatteryLimits>((_) => const BatteryLimits());
