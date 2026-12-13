import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme_tokens.dart';

/// CarCare Design System V1 – Material 3 themes built from [BrandColors].
///
/// * Light: visibly blue (Light Blue background, Electric Blue actions,
///   Midnight Navy text).
/// * Dark: deep navy surfaces with controlled Electric Blue highlights.
///
/// All text/background pairs meet WCAG AA (4.5:1 for text, 3:1 for input
/// borders and focus rings), as required by PRD NFR-07. They are checked in
/// test/app/theme_test.dart.
abstract final class AppTheme {
  /// Hebrew UI uses Heebo; English UI uses Inter. Each falls back to the
  /// other, so a Hebrew word in the English UI (or an email address in the
  /// Hebrew UI) still renders in a brand typeface.
  static String fontFamilyFor(Locale locale) =>
      locale.languageCode == 'he' ? 'Heebo' : 'Inter';

  static List<String> _fallbackFor(Locale locale) =>
      locale.languageCode == 'he' ? const ['Inter'] : const ['Heebo'];

  static ThemeData light(Locale locale) => _build(
    locale: locale,
    scaffold: BrandColors.lightBlue,
    tokens: AppColorTokens.light,
    scheme: const ColorScheme(
      brightness: Brightness.light,
      primary: BrandColors.electricBlue,
      onPrimary: BrandColors.white,
      primaryContainer: Color(0xFFD5E4FB),
      onPrimaryContainer: BrandColors.midnightNavy,
      secondary: BrandColors.deepBlue,
      onSecondary: BrandColors.white,
      secondaryContainer: Color(0xFFD5E4FB),
      onSecondaryContainer: BrandColors.midnightNavy,
      tertiary: BrandColors.deepBlue,
      onTertiary: BrandColors.white,
      error: Color(0xFFB3261E),
      onError: BrandColors.white,
      errorContainer: Color(0xFFFDE4E2),
      onErrorContainer: Color(0xFF7A1A15),
      surface: BrandColors.white,
      onSurface: BrandColors.midnightNavy,
      onSurfaceVariant: Color(0xFF44546A),
      surfaceContainerLowest: BrandColors.white,
      surfaceContainerLow: Color(0xFFF5F9FF),
      surfaceContainer: Color(0xFFEEF4FF),
      surfaceContainerHigh: Color(0xFFE3ECFA),
      surfaceContainerHighest: Color(0xFFD5E4FB),
      outline: Color(0xFF6B7D96),
      outlineVariant: Color(0xFFC9D7EC),
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: BrandColors.midnightNavy,
      onInverseSurface: BrandColors.white,
      inversePrimary: Color(0xFF7AA7FF),
      surfaceTint: Colors.transparent,
    ),
    secondaryButtonForeground: BrandColors.deepBlue,
  );

  static ThemeData dark(Locale locale) => _build(
    locale: locale,
    scaffold: BrandColors.midnightNavy,
    tokens: AppColorTokens.dark,
    scheme: const ColorScheme(
      brightness: Brightness.dark,
      // Lighter blue for links, focus and outlines: Electric Blue itself is
      // below 4.5:1 on navy. Filled buttons still use Electric Blue.
      primary: Color(0xFF7AA7FF),
      onPrimary: BrandColors.midnightNavy,
      primaryContainer: BrandColors.deepBlue,
      onPrimaryContainer: Color(0xFFF2F6FC),
      secondary: Color(0xFFA9C4F5),
      onSecondary: BrandColors.midnightNavy,
      secondaryContainer: BrandColors.deepBlue,
      onSecondaryContainer: Color(0xFFF2F6FC),
      tertiary: Color(0xFFA9C4F5),
      onTertiary: BrandColors.midnightNavy,
      error: Color(0xFFFFB4AB),
      onError: Color(0xFF5C1D1A),
      errorContainer: Color(0xFF5C1D1A),
      onErrorContainer: Color(0xFFFFDAD6),
      surface: Color(0xFF132840),
      onSurface: Color(0xFFF2F6FC),
      onSurfaceVariant: Color(0xFFA9BBD3),
      surfaceContainerLowest: Color(0xFF0A1622),
      surfaceContainerLow: Color(0xFF102236),
      surfaceContainer: Color(0xFF132840),
      surfaceContainerHigh: Color(0xFF18304B),
      surfaceContainerHighest: BrandColors.deepBlue,
      outline: Color(0xFF6B84A3),
      outlineVariant: Color(0xFF263F5C),
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: BrandColors.lightBlue,
      onInverseSurface: BrandColors.midnightNavy,
      inversePrimary: BrandColors.electricBlue,
      surfaceTint: Colors.transparent,
    ),
    secondaryButtonForeground: const Color(0xFFF2F6FC),
  );

  static ThemeData _build({
    required Locale locale,
    required Color scaffold,
    required AppColorTokens tokens,
    required ColorScheme scheme,
    required Color secondaryButtonForeground,
  }) {
    final isDark = scheme.brightness == Brightness.dark;
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: fontFamilyFor(locale),
      fontFamilyFallback: _fallbackFor(locale),
      scaffoldBackgroundColor: scaffold,
      // Keeps every interactive element at least 48x48 dp (NFR-07).
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      extensions: [tokens],
    );
    final text = _textTheme(base.textTheme);

    const buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(AppRadii.button)),
    );
    final focusRing = BorderSide(
      color: tokens.focusRing,
      width: AppSizes.focusRingWidth,
    );
    WidgetStateProperty<BorderSide?> sideWithFocus(BorderSide? normal) =>
        WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.focused) ? focusRing : normal,
        );

    OutlineInputBorder inputBorder(Color color, [double width = 1.2]) =>
        OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.input)),
          borderSide: BorderSide(color: color, width: width),
        );

    return base.copyWith(
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffold,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(color: scheme.onSurface),
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      iconTheme: IconThemeData(color: scheme.onSurfaceVariant, size: 24),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.card)),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 18,
        ),
        border: inputBorder(scheme.outline),
        enabledBorder: inputBorder(scheme.outline),
        disabledBorder: inputBorder(scheme.outline.withValues(alpha: 0.4)),
        focusedBorder: inputBorder(scheme.primary, 2.5),
        errorBorder: inputBorder(scheme.error, 1.5),
        focusedErrorBorder: inputBorder(scheme.error, 2.5),
        labelStyle: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
        floatingLabelStyle: WidgetStateTextStyle.resolveWith((s) {
          final color = s.contains(WidgetState.error)
              ? scheme.error
              : s.contains(WidgetState.focused)
              ? scheme.primary
              : scheme.onSurfaceVariant;
          return text.bodyLarge!.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          );
        }),
        prefixIconColor: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.error)
              ? scheme.error
              : s.contains(WidgetState.focused)
              ? scheme.primary
              : scheme.onSurfaceVariant,
        ),
        suffixIconColor: scheme.onSurfaceVariant,
        errorStyle: text.bodySmall?.copyWith(
          color: scheme.error,
          fontWeight: FontWeight.w500,
        ),
        errorMaxLines: 3,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(
            Size(AppSizes.minTouchTarget, AppSizes.buttonHeight),
          ),
          shape: const WidgetStatePropertyAll(buttonShape),
          textStyle: WidgetStatePropertyAll(text.labelLarge),
          // Electric Blue with white text in both themes (5.17:1).
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled)
                ? scheme.onSurface.withValues(alpha: 0.12)
                : BrandColors.electricBlue,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled)
                ? scheme.onSurface.withValues(alpha: 0.6)
                : BrandColors.white,
          ),
          overlayColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.pressed)
                ? BrandColors.white.withValues(alpha: 0.18)
                : s.contains(WidgetState.hovered) ||
                      s.contains(WidgetState.focused)
                ? BrandColors.white.withValues(alpha: 0.10)
                : null,
          ),
          side: sideWithFocus(null),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(
            Size(AppSizes.minTouchTarget, AppSizes.buttonHeight),
          ),
          shape: const WidgetStatePropertyAll(buttonShape),
          textStyle: WidgetStatePropertyAll(text.labelLarge),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled)
                ? scheme.onSurface.withValues(alpha: 0.6)
                : secondaryButtonForeground,
          ),
          side: sideWithFocus(BorderSide(color: scheme.outline, width: 1.2)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(
            Size(AppSizes.minTouchTarget, AppSizes.minTouchTarget),
          ),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(12)),
            ),
          ),
          textStyle: WidgetStatePropertyAll(
            text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled)
                ? scheme.onSurface.withValues(alpha: 0.6)
                : scheme.primary,
          ),
          side: sideWithFocus(null),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(
            Size(AppSizes.minTouchTarget, AppSizes.minTouchTarget),
          ),
          side: sideWithFocus(null),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.card)),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        textStyle: text.bodyLarge?.copyWith(color: scheme.onSurface),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant),
    );
  }

  static TextTheme _textTheme(TextTheme base) => base.copyWith(
    headlineMedium: base.headlineMedium?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -0.4,
    ),
    headlineSmall: base.headlineSmall?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -0.2,
    ),
    titleLarge: base.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    labelLarge: base.labelLarge?.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w600,
    ),
    bodyLarge: base.bodyLarge?.copyWith(height: 1.45),
    bodyMedium: base.bodyMedium?.copyWith(height: 1.45),
  );
}
