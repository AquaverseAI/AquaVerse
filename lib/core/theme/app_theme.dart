import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';

/// Colours that carry meaning on top of the Material scheme.
@immutable
class AquaColors extends ThemeExtension<AquaColors> {
  const AquaColors({
    required this.good,
    required this.goodTint,
    required this.watch,
    required this.watchTint,
    required this.critical,
    required this.criticalTint,
    required this.unknown,
    required this.unknownTint,
    required this.water,
    required this.waterDeep,
    required this.earth,
  });

  final Color good, goodTint;
  final Color watch, watchTint;
  final Color critical, criticalTint;
  final Color unknown, unknownTint;

  /// The pond drawing: water by depth, and the bund around it.
  final Color water, waterDeep, earth;

  static const light = AquaColors(
    good: Color(0xFF17694A),
    goodTint: Color(0xFFDCF1E6),
    watch: Color(0xFF7A4B00),
    watchTint: Color(0xFFFCEBC8),
    critical: Color(0xFFB3261E),
    criticalTint: Color(0xFFFBE4E1),
    unknown: Color(0xFF4A6572),
    unknownTint: Color(0xFFE3EBEE),
    water: Color(0xFF7FCBD0),
    waterDeep: Color(0xFF0B6E7F),
    earth: Color(0xFFB79A78),
  );

  static const dark = AquaColors(
    good: Color(0xFF7FDDB0),
    goodTint: Color(0xFF0B3A29),
    watch: Color(0xFFFFCB70),
    watchTint: Color(0xFF402B05),
    critical: Color(0xFFFFB4A9),
    criticalTint: Color(0xFF4A1712),
    unknown: Color(0xFF9DB6C1),
    unknownTint: Color(0xFF17323F),
    water: Color(0xFF2F8C98),
    waterDeep: Color(0xFF0D4654),
    earth: Color(0xFF6B5740),
  );

  Color ofStatus(PondStatus status) => switch (status) {
    PondStatus.good => good,
    PondStatus.watch => watch,
    PondStatus.critical => critical,
    PondStatus.unknown => unknown,
  };

  Color tintOf(PondStatus status) => switch (status) {
    PondStatus.good => goodTint,
    PondStatus.watch => watchTint,
    PondStatus.critical => criticalTint,
    PondStatus.unknown => unknownTint,
  };

  @override
  AquaColors copyWith() => this;

  @override
  AquaColors lerp(AquaColors? other, double t) => t < 0.5 ? this : other ?? this;
}

extension AquaTheme on BuildContext {
  AquaColors get aqua => Theme.of(this).extension<AquaColors>()!;
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get texts => Theme.of(this).textTheme;
}

/// Light for sunlight at the pond, dark for night checks. Type is the phone's
/// own face, because it is the one that carries Tamil, Telugu and Devanagari.
abstract final class AppTheme {
  /// Readable status and navigation bar icons on a page of this brightness.
  static SystemUiOverlayStyle systemBars(Brightness page) {
    final icons = page == Brightness.light ? Brightness.dark : Brightness.light;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: icons,
      statusBarBrightness: page,
      systemNavigationBarColor: (page == Brightness.light ? light : dark).colorScheme.surface,
      systemNavigationBarIconBrightness: icons,
    );
  }

  static final light = _build(
    const ColorScheme.light(
      primary: Color(0xFF0B6E7F),
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFCFEBEE),
      onPrimaryContainer: Color(0xFF053B45),
      secondary: Color(0xFF0B2F45),
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFCFEBEE),
      onSecondaryContainer: Color(0xFF053B45),
      surface: Colors.white,
      onSurface: Color(0xFF0B2F45),
      onSurfaceVariant: Color(0xFF4A6572),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Color(0xFFF7FBFB),
      surfaceContainer: Color(0xFFEFF6F7),
      surfaceContainerHigh: Color(0xFFE6F0F2),
      surfaceContainerHighest: Color(0xFFDDEAED),
      outline: Color(0xFF6D8894),
      outlineVariant: Color(0xFFCFE0E4),
      error: Color(0xFFB3261E),
      onError: Colors.white,
    ),
    const Color(0xFFF1F7F8),
    AquaColors.light,
  );

  static final dark = _build(
    const ColorScheme.dark(
      primary: Color(0xFF6CCFD9),
      onPrimary: Color(0xFF03272E),
      primaryContainer: Color(0xFF0D4654),
      onPrimaryContainer: Color(0xFFCFEBEE),
      secondary: Color(0xFFE4F0F3),
      onSecondary: Color(0xFF08202D),
      secondaryContainer: Color(0xFF0D4654),
      onSecondaryContainer: Color(0xFFCFEBEE),
      surface: Color(0xFF0E2A3A),
      onSurface: Color(0xFFE4F0F3),
      onSurfaceVariant: Color(0xFF9DB6C1),
      surfaceContainerLowest: Color(0xFF061A26),
      surfaceContainerLow: Color(0xFF0B2432),
      surfaceContainer: Color(0xFF0E2A3A),
      surfaceContainerHigh: Color(0xFF143444),
      surfaceContainerHighest: Color(0xFF1A3E50),
      outline: Color(0xFF7593A0),
      outlineVariant: Color(0xFF1F4153),
      error: Color(0xFFFFB4A9),
      onError: Color(0xFF4A1712),
    ),
    const Color(0xFF061A26),
    AquaColors.dark,
  );

  static ThemeData _build(ColorScheme colors, Color page, AquaColors aqua) {
    final ink = colors.onSurface;
    TextStyle text(double size, FontWeight weight, double height, [Color? color]) => TextStyle(
      fontFamily: 'Roboto',
      fontSize: size,
      fontWeight: weight,
      height: height,
      color: color ?? ink,
      fontFamilyFallback: const ['Noto Sans Tamil', 'Noto Sans Telugu', 'Noto Sans Devanagari'],
    );

    // Tall line heights: Tamil and Telugu vowel signs clip below about 1.35.
    final texts = TextTheme(
      displayMedium: text(40, FontWeight.w700, 1.1),
      headlineMedium: text(26, FontWeight.w700, 1.35),
      headlineSmall: text(22, FontWeight.w700, 1.4),
      titleLarge: text(19, FontWeight.w700, 1.4),
      titleMedium: text(16, FontWeight.w600, 1.45),
      titleSmall: text(14, FontWeight.w600, 1.45),
      bodyLarge: text(16, FontWeight.w400, 1.55),
      bodyMedium: text(15, FontWeight.w400, 1.55),
      bodySmall: text(13, FontWeight.w400, 1.5, colors.onSurfaceVariant),
      labelLarge: text(16, FontWeight.w600, 1.4),
      labelMedium: text(13, FontWeight.w600, 1.4),
      labelSmall: text(12, FontWeight.w500, 1.4, colors.onSurfaceVariant),
    );
    final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
    const buttonSize = Size(64, 52);
    const buttonPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 12);

    return ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      scaffoldBackgroundColor: page,
      textTheme: texts,
      extensions: [aqua],
      appBarTheme: AppBarTheme(
        backgroundColor: page,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: texts.titleLarge,
      ),
      dividerTheme: DividerThemeData(color: colors.outlineVariant, space: 1, thickness: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        errorMaxLines: 3,
        helperMaxLines: 3,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.primary, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: texts.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: buttonShape,
          side: BorderSide(color: colors.outline),
          textStyle: texts.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48), textStyle: texts.labelLarge),
      ),
      chipTheme: ChipThemeData(
        labelStyle: texts.titleSmall,
        side: BorderSide(color: colors.outline),
        selectedColor: colors.primaryContainer,
        backgroundColor: colors.surface,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        showCheckmark: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colors.primaryContainer,
        labelTextStyle: WidgetStatePropertyAll(texts.labelSmall!.copyWith(color: ink)),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      listTileTheme: ListTileThemeData(
        titleTextStyle: texts.titleMedium,
        subtitleTextStyle: texts.bodySmall,
        minVerticalPadding: 12,
      ),
    );
  }
}
