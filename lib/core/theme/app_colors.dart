import 'package:flutter/material.dart';

/// Locked theme color tokens for AquaVerse AI.
/// Full 5-swatch palette: Electric Cyan -> Bright Cyan -> Vibrant Cyan-Teal -> Deep Teal -> Dark Teal
/// With crisp black reading text (#031622) for high-contrast field legibility.
abstract class AppColors {
  // ── User 5-Swatch Palette Tokens ──────────────────────────────────────────
  static const Color swatchCyanElectric = Color(0xFF00FFFF); // Swatch 1: Glow / Neon Accent
  static const Color swatchCyanBright   = Color(0xFF00DEDE); // Swatch 2: Bright Border / Active Stroke
  static const Color swatchCyanTeal     = Color(0xFF00BDBD); // Swatch 3: Vibrant Mid Accent
  static const Color swatchTealDeep     = Color(0xFF009E9E); // Swatch 4: Brand CTA Primary
  static const Color swatchTealDark     = Color(0xFF008080); // Swatch 5: Foundation Dark Anchor

  // ── Brand Primary (Aqua/Teal Scale) ────────────────────────────────────────
  static const Color primary900 = Color(0xFF004D4D);
  static const Color primary800 = Color(0xFF006666);
  static const Color primary700 = Color(0xFF008080); // swatchTealDark
  static const Color primary600 = Color(0xFF009E9E); // swatchTealDeep
  static const Color primary500 = Color(0xFF009E9E); // Primary CTA
  static const Color primary400 = Color(0xFF00BDBD); // swatchCyanTeal
  static const Color primary300 = Color(0xFF00DEDE); // swatchCyanBright
  static const Color primary200 = Color(0xFF7AFFFF);
  static const Color primary100 = Color(0xFFE6FFFF);

  // ── Brand Mountain (Deep Blue / Dark Tones) ────────────────────────────────
  static const Color mountain900 = Color(0xFF031622);
  static const Color mountain700 = Color(0xFF0C2B3E);
  static const Color mountain500 = Color(0xFF1E4860);
  static const Color mountain200 = Color(0xFFCBEAF0);

  // ── Natural Green Accent ───────────────────────────────────────────────────
  static const Color green700 = Color(0xFF1E824C);
  static const Color green600 = Color(0xFF22C55E); // Success
  static const Color green200 = Color(0xFFCDEEE3);
  static const Color green100 = Color(0xFFEAF8F3);

  // ── Surface / Background ───────────────────────────────────────────────────
  static const Color background = Color(0xFFF6FBFB);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFCCEAEA);
  static const Color borderStrong = Color(0xFF00DEDE); // swatchCyanBright
  
  static const Color surfaceSoft = Color(0xFFF2FBFB);
  static const Color surfaceAqua = Color(0xFFE6FCFC);
  static const Color surfaceGreen = Color(0xFFEFF9F5);

  // ── High-Contrast Black Reading Text ───────────────────────────────────────
  static const Color textPrimary = Color(0xFF031622); // Deep rich black for reading
  static const Color textSecondary = Color(0xFF1E293B); // Charcoal black secondary
  static const Color textMuted = Color(0xFF475569); // Slate muted reading text
  static const Color textDisabled = Color(0xFF94A3B8);

  // ── Semantic ───────────────────────────────────────────────────────────────
  static const Color warning = Color(0xFFE8A33A);
  static const Color critical = Color(0xFFE45D67);
  static const Color info = Color(0xFF009E9E);
  
  static const Color criticalSurface = Color(0xFFFFF0F1);
  static const Color criticalBorder = Color(0xFFF2C0C5);
  
  static const Color warningSurface = Color(0xFFFFF7E8);
  static const Color warningBorder = Color(0xFFF2D7A5);
  
  static const Color infoSurface = Color(0xFFE6FCFC);
  static const Color infoBorder = Color(0xFF80ECEC);

  // ── Risk Tier Tokens ───────────────────────────────────────────────────────
  static const Color riskLow = Color(0xFF009E9E); // In-palette Deep Teal
  static const Color riskMedium = Color(0xFFF59E0B); // Amber
  static const Color riskHigh = Color(0xFFEF4444); // Red

  // ── Language Select Tokens (PRD-AV Language Picker Palette) ──────────────
  static const Color langBgPrimary = Color(0xFFFFFFFF);
  static const Color langBgSurface = Color(0xFFF2FBFB);
  static const Color langBgSelected = Color(0xFFE0FAFA);
  static const Color langBorderDefault = Color(0xFFCCEAEA);
  static const Color langBorderSelected = Color(0xFF009E9E);
  static const Color langAccentPrimary = Color(0xFF009E9E);
  static const Color langAccentSeagreen = Color(0xFF008080);
  static const Color langTextPrimary = Color(0xFF031622); // Black text for reading
  static const Color langTextSecondary = Color(0xFF1E293B);
  static const Color langTextOnAccent = Color(0xFFFFFFFF);
  static const Color langCheckIcon = Color(0xFF009E9E);
  static const Color langSearchBg = Color(0xFFF0F9F9);
  static const Color langSearchPlaceholder = Color(0xFF475569);
  static const Color langFlagCodeText = Color(0xFF031622);

  static const LinearGradient langCtaGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [
      Color(0xFF008080), // swatchTealDark
      Color(0xFF009E9E), // swatchTealDeep
      Color(0xFF00BDBD), // swatchCyanTeal
    ],
  );

  // ── 3D Depth Gradient System ──────────────────────────────────────────────
  static const LinearGradient gradient3DPrimary = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    stops: [0.0, 0.55, 1.0],
    colors: [
      Color(0xFF008080), // swatchTealDark
      Color(0xFF009E9E), // swatchTealDeep
      Color(0xFF00BDBD), // swatchCyanTeal
    ],
  );

  /// Medium-risk variant: amber family
  static const LinearGradient gradient3DMediumRisk = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    stops: [0.0, 0.50, 1.0],
    colors: [
      Color(0xFFD97706),
      Color(0xFFF59E0B),
      Color(0xFFFFBB34),
    ],
  );

  /// High-risk variant: red family
  static const LinearGradient gradient3DHighRisk = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    stops: [0.0, 0.50, 1.0],
    colors: [
      Color(0xFFB91C1C),
      Color(0xFFEF4444),
      Color(0xFFF87171),
    ],
  );

  /// Soft ambient background: very faint underwater-light feel.
  static const RadialGradient gradientBgAmbient = RadialGradient(
    center: Alignment(0.0, -0.8),
    radius: 1.4,
    colors: [
      Color(0xFFEAFBFB),
      Color(0xFFFFFFFF),
    ],
    stops: [0.0, 0.65],
  );

  /// Aqua glow: radial, used as a halo behind risk disc, mic button, bell, buttons.
  static const RadialGradient gradientAquaGlow = RadialGradient(
    center: Alignment.center,
    radius: 1.0,
    colors: [
      Color(0x6600FFFF), // 40% alpha Electric Cyan
      Color(0x0000FFFF), // 0% alpha
    ],
    stops: [0.0, 0.70],
  );

  /// Glass card gradient: semi-transparent white frosted surface.
  static const LinearGradient gradientCardGlass = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    stops: [0.0, 1.0],
    colors: [
      Color(0xDDFFFFFF),
      Color(0xAAF2FBFB),
    ],
  );

  /// Tier shadows: palette-tinted, not gray/black.
  static const Color shadowTier1 = Color(0x1F008080);
  static const Color shadowTier2 = Color(0x33008080);

  // ===========================================================================
  // LEGACY ALIASES (Do not use for new UI, mapped to prevent compilation errors)
  // ===========================================================================
  static const Color deepNavy = Color(0xFF031622);
  static const Color midBlue = Color(0xFF009E9E);
  static const Color seaGreen = Color(0xFF009E9E);
  static const Color brightMint = Color(0xFF00BDBD);
  static const Color aqua = Color(0xFF009E9E);
  static const Color lightCyan = Color(0xFF00DEDE);
  static const Color paleSky = Color(0xFFCCEAEA);
  static const Color scaffoldBg = background;
  static const Color cardBg = surface;
  static const Color paleSkyBg = surfaceAqua;
  static const Color success = Color(0xFF22C55E);
  static const Color divider = border;
}
