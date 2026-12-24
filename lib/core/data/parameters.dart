import '../../l10n/app_localizations.dart';

/// A water measurement, with the range the server accepts.
enum Parameter {
  oxygen('dissolved_oxygen_mgl', 'mg/L', 0, 30),
  ph('ph', '', 0, 14),
  temperature('temperature_c', '°C', 0, 50),
  salinity('salinity_ppt', 'ppt', 0, 60),
  ammonia('ammonia_nh3_mgl', 'mg/L', 0, 50),
  turbidity('turbidity_ntu', 'NTU', 0, 4000);

  const Parameter(this.key, this.unit, this.min, this.max);

  final String key;
  final String unit;
  final double min;
  final double max;

  static Parameter? of(String? key) => values.where((p) => p.key == key).firstOrNull;

  String label(AppLocalizations l) => switch (this) {
        oxygen => l.oxygen,
        ph => l.ph,
        temperature => l.temperature,
        salinity => l.salinity,
        ammonia => l.ammonia,
        turbidity => l.turbidity,
      };

  String format(double value) => unit.isEmpty ? trim(value) : '${trim(value)} $unit';
}

/// At most two decimals, without trailing zeros.
String trim(double value) {
  final text = value.toStringAsFixed(2);
  return text.replaceFirst(RegExp(r'\.?0+$'), '');
}

/// Oxygen limits per species. The same values the server uses for alerts
/// (ml/serving/m3/sim/species.py), kept here so warnings work offline.
enum Species {
  vannamei('vannamei', 4.0, 1.5),
  tilapia('gift_tilapia', 3.0, 1.0),
  magur('magur_catfish', 1.5, 0.3);

  const Species(this.key, this.oxygenLimit, this.oxygenLethal);

  final String key;

  /// Below this the animals are stressed.
  final double oxygenLimit;
  final double oxygenLethal;

  static const _names = {
    'vannamei': vannamei,
    'litopenaeus vannamei': vannamei,
    'gift_tilapia': tilapia,
    'gift tilapia': tilapia,
    'oreochromis niloticus': tilapia,
    'tilapia': tilapia,
    'magur_catfish': magur,
    'magur catfish': magur,
    'clarias magur': magur,
    'catfish': magur,
  };

  /// Unlisted species use the strictest limit, as on the server.
  static Species of(String? text) => _names[text?.trim().toLowerCase()] ?? vannamei;

  String label(AppLocalizations l) => switch (this) {
        vannamei => l.speciesVannamei,
        tilapia => l.speciesTilapia,
        magur => l.speciesMagur,
      };
}

/// The server's alert limits that do not depend on species.
const ammoniaLimit = 1.0;
const phRange = (6.5, 9.0);
