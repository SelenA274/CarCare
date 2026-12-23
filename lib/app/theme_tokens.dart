import 'package:flutter/material.dart';

/// CarCare Design System V1 – brand palette.
///
/// The only brand hues. Every themed colour below is derived from these or
/// from a neutral or status colour checked for WCAG contrast
/// (see test/app/theme_test.dart).
abstract final class BrandColors {
  static const Color midnightNavy = Color(0xFF0D1B2A);
  static const Color deepBlue = Color(0xFF1B3B6F);
  static const Color electricBlue = Color(0xFF2563EB);
  static const Color lightBlue = Color(0xFFEAF2FF);
  static const Color white = Color(0xFFFFFFFF);
}

/// Page backgrounds: a quiet neutral canvas, so that Electric Blue marks
/// actions and values instead of filling the page.
abstract final class AppCanvas {
  static const Color light = Color(0xFFF6F7F9);
  static const Color dark = Color(0xFF090C11);
}

/// Font weights. Emphasis comes from size and colour first; nothing is
/// heavier than [strong].
abstract final class AppFontWeights {
  static const FontWeight strong = FontWeight.w600;
  static const FontWeight medium = FontWeight.w500;
}

/// Spacing scale (dp). Use these instead of ad-hoc numbers.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Horizontal page padding.
  static const double page = 24;

  /// Maximum content width on large phones, so lines stay readable.
  static const double maxContentWidth = 480;
}

/// Corner radii (dp).
abstract final class AppRadii {
  static const double card = 16;
  static const double input = 12;
  static const double button = 12;
  static const double sheet = 28;
}

/// Component sizes (dp).
abstract final class AppSizes {
  /// Minimum touch target (PRD NFR-07).
  static const double minTouchTarget = 48;
  static const double buttonHeight = 56;
  static const double focusRingWidth = 3;
}

/// Theme-dependent colours that Material's [ColorScheme] has no slot for.
@immutable
class AppColorTokens extends ThemeExtension<AppColorTokens> {
  const AppColorTokens({
    required this.heroStart,
    required this.heroEnd,
    required this.heroForeground,
    required this.heroMuted,
    required this.heroGlow,
    required this.focusRing,
    required this.success,
    required this.onSuccessContainer,
    required this.successContainer,
    required this.infoContainer,
    required this.onInfoContainer,
    required this.logoForeground,
  });

  /// Split-design hero (upper section): always dark in both themes.
  final Color heroStart;
  final Color heroEnd;
  final Color heroForeground;
  final Color heroMuted;
  final Color heroGlow;

  /// Outline drawn around a focused control (keyboard / switch access).
  final Color focusRing;

  final Color success;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color infoContainer;
  final Color onInfoContainer;

  /// Logo body colour on the regular (non-hero) background.
  final Color logoForeground;

  static const AppColorTokens light = AppColorTokens(
    heroStart: AppCanvas.dark,
    heroEnd: Color(0xFF12233D),
    heroForeground: BrandColors.white,
    heroMuted: Color(0xFFC5D3E8),
    heroGlow: BrandColors.electricBlue,
    focusRing: BrandColors.midnightNavy,
    success: Color(0xFF1E7A46),
    successContainer: Color(0xFFDCF3E4),
    onSuccessContainer: Color(0xFF14532D),
    infoContainer: Color(0xFFE4ECFD),
    onInfoContainer: BrandColors.midnightNavy,
    logoForeground: BrandColors.midnightNavy,
  );

  static const AppColorTokens dark = AppColorTokens(
    heroStart: AppCanvas.dark,
    heroEnd: Color(0xFF12233D),
    heroForeground: BrandColors.white,
    heroMuted: Color(0xFFC5D3E8),
    heroGlow: BrandColors.electricBlue,
    focusRing: BrandColors.white,
    success: Color(0xFF7DDBA3),
    successContainer: Color(0xFF12372A),
    onSuccessContainer: Color(0xFFB7F0CB),
    infoContainer: Color(0xFF14233C),
    onInfoContainer: Color(0xFFF5F7FA),
    logoForeground: BrandColors.white,
  );

  static AppColorTokens of(BuildContext context) =>
      Theme.of(context).extension<AppColorTokens>()!;

  @override
  AppColorTokens copyWith() => this;

  @override
  AppColorTokens lerp(AppColorTokens? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColorTokens(
      heroStart: l(heroStart, other.heroStart),
      heroEnd: l(heroEnd, other.heroEnd),
      heroForeground: l(heroForeground, other.heroForeground),
      heroMuted: l(heroMuted, other.heroMuted),
      heroGlow: l(heroGlow, other.heroGlow),
      focusRing: l(focusRing, other.focusRing),
      success: l(success, other.success),
      successContainer: l(successContainer, other.successContainer),
      onSuccessContainer: l(onSuccessContainer, other.onSuccessContainer),
      infoContainer: l(infoContainer, other.infoContainer),
      onInfoContainer: l(onInfoContainer, other.onInfoContainer),
      logoForeground: l(logoForeground, other.logoForeground),
    );
  }
}
