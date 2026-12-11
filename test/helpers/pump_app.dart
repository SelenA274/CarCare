import 'package:car_care/app/app.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_auth_repository.dart';

/// Pumps the full [CarCareApp] with a fake repository and settles.
Future<void> pumpCarCareApp(
  WidgetTester tester, {
  required FakeAuthRepository repository,
  Locale locale = CarCareApp.defaultLocale,
}) async {
  // A phone-sized surface so the whole SCR-01 form is on screen.
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    CarCareApp(authRepository: repository, locale: locale),
  );
  await tester.pumpAndSettle();
}

/// The localized strings for [locale], to assert on real resource text
/// instead of duplicated literals.
Future<AppLocalizations> l10nFor(Locale locale) =>
    AppLocalizations.delegate.load(locale);
