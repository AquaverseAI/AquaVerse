import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/data/parameters.dart';
import '../core/models/models.dart';
import '../core/network/api_failure.dart';
import '../l10n/app_localizations.dart';

extension LocalText on BuildContext {
  AppLocalizations get l => AppLocalizations.of(this);

  String date(DateTime at) =>
      DateFormat.MMMd(Localizations.localeOf(this).languageCode).format(at.toLocal());

  String time(DateTime at) =>
      DateFormat.jm(Localizations.localeOf(this).languageCode).format(at.toLocal());

  String dateTime(DateTime at) => '${date(at)}, ${time(at)}';
}

/// Grouped the Indian way: 2,40,000.
String formatCount(int n) => NumberFormat.decimalPattern('en_IN').format(n);

extension LocalPhrases on AppLocalizations {
  String ago(DateTime at, DateTime now) {
    final age = now.difference(at);
    if (age.inMinutes < 1) return justNow;
    if (age.inHours < 1) return minutesAgo(age.inMinutes);
    if (age.inHours < 48) return hoursAgo(age.inHours);
    return daysAgo(age.inDays);
  }

  String source(String source) => switch (source) {
        'sensor' => sourceSensor,
        'simulated' => sourceSimulated,
        'import' => sourceImport,
        _ => sourceManual,
      };

  String status(PondStatus status) => switch (status) {
        PondStatus.good => statusGood,
        PondStatus.watch => statusWatch,
        PondStatus.critical => statusCritical,
        PondStatus.unknown => statusUnknown,
      };

  String statusLine(PondStatus status) => switch (status) {
        PondStatus.good => statusGoodLine,
        PondStatus.watch => statusWatchLine,
        PondStatus.critical => statusCriticalLine,
        PondStatus.unknown => statusUnknownLine,
      };

  /// Names the problem when it is oxygen, instead of a general warning. [short]
  /// is for the home-screen widget, where a longer text would lose its end:
  /// what to do.
  String pondLine(PondSummary pond, DateTime now, {bool short = false}) {
    final status = pond.statusAt(now);
    final oxygen = pond.latest[Parameter.oxygen.key];
    final species = Species.of(pond.pond.species);
    final isLow = oxygen != null &&
        oxygen.value < species.oxygenLimit &&
        now.difference(oxygen.recordedAt) <= PondSummary.freshFor;
    if (!isLow || status != PondStatus.watch) return statusLine(status);
    final limit = trim(species.oxygenLimit);
    return short ? widgetOxygenLow(limit) : oxygenBelowLimit(limit, species.label(this));
  }

  String failure(FailureKind kind) => switch (kind) {
        FailureKind.offline => failOffline,
        FailureKind.signedOut => sessionExpired,
        FailureKind.forbidden => failForbidden,
        FailureKind.notFound => failNotFound,
        FailureKind.conflict => failConflict,
        FailureKind.invalid => failInvalid,
        FailureKind.rateLimited => failBusy,
        FailureKind.server => failServer,
      };

  String alertTitle(PondAlert alert) => switch (alert.alertType) {
        'low_dissolved_oxygen' => alertOxygen,
        'high_ammonia' => alertAmmonia,
        'ph_out_of_range' => alertPh,
        _ => alert.title,
      };

  String taskKindName(String kind) => switch (kind) {
        'aeration' => taskAeration,
        'feeding' => taskFeeding,
        'water_exchange' => taskWater,
        'sampling' => taskSampling,
        _ => taskOther,
      };

  String trayName(String tray) => switch (tray) {
        'empty' => trayEmpty,
        'partial' => trayPartial,
        _ => trayFull,
      };
}
