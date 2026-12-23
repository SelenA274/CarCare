import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme_tokens.dart';

/// CarCare Design System V1 – Material 3 themes built from [BrandColors].
///
/// * Light: a soft grey canvas with white cards and Midnight Navy text.
/// * Dark: near-black surfaces, separated by hairline borders.
///
/// Electric Blue is the only accent in both: actions, links and key values.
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
    scaffold: AppCanvas.light,
    tokens: AppColorTokens.light,
    scheme: const ColorScheme(
      brightness: Brightness.light,
      primary: BrandColors.electricBlue,
      onPrimary: BrandColors.white,
      primaryContainer: Color(0xFFE4ECFD),
      onPrimaryContainer: BrandColors.midnightNavy,
      secondary: BrandColors.deepBlue,
      onSecondary: BrandColors.white,
      secondaryContainer: Color(0xFFE4ECFD),
      onSecondaryContainer: BrandColors.midnightNavy,
      tertiary: BrandColors.deepBlue,
      onTertiary: BrandColors.white,
      error: Color(0xFFB3261E),
      onError: BrandColors.white,
      errorContainer: Color(0xFFFDE4E2),
      onErrorContainer: Color(0xFF7A1A15),
      surface: BrandColors.white,
      onSurface: BrandColors.midnightNavy,
      onSurfaceVariant: Color(0xFF556070),
      surfaceContainerLowest: BrandColors.white,
      surfaceContainerLow: Color(0xFFFAFBFC),
      surfaceContainer: Color(0xFFF1F3F6),
      surfaceContainerHigh: Color(0xFFF6F7F9),
      surfaceContainerHighest: Color(0xFFE8EBF0),
      outline: Color(0xFF7A8495),
      outlineVariant: Color(0xFFE1E5EB),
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
    scaffold: AppCanvas.dark,
    tokens: AppColorTokens.dark,
    scheme: const ColorScheme(
      brightness: Brightness.dark,
      // Lighter blue for links, focus and outlines: Electric Blue itself is
      // below 4.5:1 on the dark surfaces. Filled buttons still use Electric Blue.
      primary: Color(0xFF8DB2FF),
      onPrimary: BrandColors.midnightNavy,
      primaryContainer: Color(0xFF182B4D),
      onPrimaryContainer: Color(0xFFF5F7FA),
      secondary: Color(0xFFA9C4F5),
      onSecondary: BrandColors.midnightNavy,
      secondaryContainer: Color(0xFF182B4D),
      onSecondaryContainer: Color(0xFFF5F7FA),
      tertiary: Color(0xFFA9C4F5),
      onTertiary: BrandColors.midnightNavy,
      error: Color(0xFFFFB4AB),
      onError: Color(0xFF5C1D1A),
      errorContainer: Color(0xFF5C1D1A),
      onErrorContainer: Color(0xFFFFDAD6),
      surface: Color(0xFF10151D),
      onSurface: Color(0xFFF5F7FA),
      onSurfaceVariant: Color(0xFF9AA5B5),
      surfaceContainerLowest: Color(0xFF06080C),
      surfaceContainerLow: Color(0xFF0D1118),
      surfaceContainer: Color(0xFF10151D),
      surfaceContainerHigh: Color(0xFF181F2A),
      surfaceContainerHighest: Color(0xFF1C2430),
      outline: Color(0xFF6B7688),
      outlineVariant: Color(0xFF232B37),
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: Color(0xFFF5F7FA),
      onInverseSurface: BrandColors.midnightNavy,
      inversePrimary: BrandColors.electricBlue,
      surfaceTint: Colors.transparent,
    ),
    secondaryButtonForeground: const Color(0xFFF5F7FA),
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
        // A hairline border separates cards; light mode adds a faint shadow.
        elevation: isDark ? 0 : 1.5,
        shadowColor: const Color(0x330D1B2A),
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
            fontWeight: AppFontWeights.strong,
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
          fontWeight: AppFontWeights.medium,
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
              borderRadius: BorderRadius.all(Radius.circular(AppRadii.button)),
            ),
          ),
          textStyle: WidgetStatePropertyAll(
            text.labelLarge?.copyWith(fontWeight: AppFontWeights.strong),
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
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.card)),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: scheme.surface),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        elevation: 2,
        shape: buttonShape,
      ),
      tabBarTheme: TabBarThemeData(dividerColor: scheme.outlineVariant),
    );
  }

  static TextTheme _textTheme(TextTheme base) => base.copyWith(
    headlineMedium: base.headlineMedium?.copyWith(
      fontWeight: AppFontWeights.strong,
      letterSpacing: -0.6,
    ),
    headlineSmall: base.headlineSmall?.copyWith(
      fontWeight: AppFontWeights.strong,
      letterSpacing: -0.4,
    ),
    // The size is explicit because the app bar uses this style before the
    // default sizes are merged in; without it, titles were 14 sp.
    titleLarge: base.titleLarge?.copyWith(
      fontSize: 20,
      fontWeight: AppFontWeights.strong,
      letterSpacing: -0.3,
    ),
    titleMedium: base.titleMedium?.copyWith(fontWeight: AppFontWeights.strong),
    labelLarge: base.labelLarge?.copyWith(
      fontSize: 16,
      fontWeight: AppFontWeights.strong,
    ),
    bodyLarge: base.bodyLarge?.copyWith(height: 1.45),
    bodyMedium: base.bodyMedium?.copyWith(height: 1.45),
  );
}
