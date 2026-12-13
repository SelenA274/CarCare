import 'package:car_care/app/app.dart';
import 'package:car_care/app/appearance/theme_preference.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_auth_repository.dart';

/// Logical phone sizes used by the responsive tests.
abstract final class PhoneSizes {
  /// iPhone SE (1st gen) / small Android.
  static const Size small = Size(320, 568);

  /// Typical modern phone (default for tests).
  static const Size standard = Size(390, 844);

  /// Large phone (e.g. Pixel 8 Pro / iPhone Pro Max).
  static const Size large = Size(430, 932);
}

/// Pumps the full [CarCareApp] with a fake repository and settles.
Future<void> pumpCarCareApp(
  WidgetTester tester, {
  required FakeAuthRepository repository,
  Locale locale = CarCareApp.defaultLocale,
  ThemePreference theme = ThemePreference.light,
  ThemeController? themeController,
  Size size = PhoneSizes.standard,
  double textScale = 1,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  await tester.pumpWidget(
    CarCareApp(
      authRepository: repository,
      locale: locale,
      themeController:
          themeController ??
          ThemeController(InMemoryThemePreferenceStore(theme)),
    ),
  );
  await tester.pumpAndSettle();
}

/// The localized strings for [locale], to assert on real resource text
/// instead of duplicated literals.
Future<AppLocalizations> l10nFor(Locale locale) =>
    AppLocalizations.delegate.load(locale);
