// Localization and direction tests.
// Traceability: PRD NFR-17, §12 (Hebrew default, Hebrew fallback), OQ-10, D3.
import 'dart:convert';
import 'dart:io';

import 'package:car_care/app/app.dart';
import 'package:car_care/features/auth/presentation/auth_screen.dart';
import 'package:car_care/features/dashboard/presentation/dashboard_screen.dart';
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/presentation/data_messages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/pump_app.dart';

Map<String, dynamic> _readArb(String name) =>
    jsonDecode(File('lib/l10n/$name').readAsStringSync())
        as Map<String, dynamic>;

Set<String> _messageKeys(Map<String, dynamic> arb) =>
    arb.keys.where((k) => !k.startsWith('@')).toSet();

void main() {
  group('resources', () {
    test('Hebrew and English ARB files define exactly the same messages', () {
      expect(
        _messageKeys(_readArb('app_en.arb')),
        _messageKeys(_readArb('app_he.arb')),
      );
    });

    test('no message is empty in either language', () {
      for (final file in ['app_he.arb', 'app_en.arb']) {
        final arb = _readArb(file);
        for (final key in _messageKeys(arb)) {
          expect((arb[key] as String).trim(), isNotEmpty, reason: '$file:$key');
        }
      }
    });

    test('every data failure has its own message in both languages', () async {
      for (final locale in const [Locale('he'), Locale('en')]) {
        final l10n = await l10nFor(locale);
        final messages = {
          for (final f in DataFailure.values) f: l10n.dataFailureMessage(f),
        };
        expect(
          messages.values.toSet(),
          hasLength(DataFailure.values.length),
          reason: '${locale.languageCode}: messages must be distinct',
        );
        expect(
          messages[DataFailure.storageQuotaExceeded],
          contains('100'),
          reason: '${locale.languageCode}: quota message names the limit',
        );
      }
    });

    test('supports exactly Hebrew and English, Hebrew is the default', () {
      expect(
        AppLocalizations.supportedLocales.map((l) => l.languageCode).toSet(),
        {'he', 'en'},
      );
      expect(CarCareApp.defaultLocale, const Locale('he'));
    });
  });

  for (final (locale, direction) in [
    (const Locale('he'), TextDirection.rtl),
    (const Locale('en'), TextDirection.ltr),
  ]) {
    group('${locale.languageCode} interface', () {
      late AppLocalizations l10n;
      setUpAll(() async => l10n = await l10nFor(locale));

      testWidgets('SCR-01 is $direction with ${locale.languageCode} text', (
        tester,
      ) async {
        final repository = FakeAuthRepository();
        addTearDown(repository.dispose);
        await pumpCarCareApp(tester, repository: repository, locale: locale);

        final context = tester.element(find.byType(AuthScreen));
        expect(Directionality.of(context), direction);
        expect(find.text(l10n.authSignInTitle), findsOneWidget);
        expect(find.text(l10n.authInternetNotice), findsOneWidget);
        expect(
          find.widgetWithText(FilledButton, l10n.authSignInButton),
          findsOneWidget,
        );
      });

      testWidgets('field labels sit on the leading side ($direction)', (
        tester,
      ) async {
        final repository = FakeAuthRepository();
        addTearDown(repository.dispose);
        await pumpCarCareApp(tester, repository: repository, locale: locale);

        final field = tester.getRect(find.byKey(const Key('auth.email')));
        final label = tester.getRect(find.text(l10n.authEmailLabel));
        if (direction == TextDirection.rtl) {
          expect(label.center.dx, greaterThan(field.center.dx));
        } else {
          expect(label.center.dx, lessThan(field.center.dx));
        }
      });

      testWidgets('SCR-02 empty state is $direction', (tester) async {
        final repository = FakeAuthRepository(
          initialUser: const AuthUser(uid: 'u'),
        );
        addTearDown(repository.dispose);
        await pumpCarCareApp(tester, repository: repository, locale: locale);

        final context = tester.element(find.byType(DashboardScreen));
        expect(Directionality.of(context), direction);
        expect(find.text(l10n.dashboardAddVehicle), findsOneWidget);
      });

      testWidgets('validation messages appear in ${locale.languageCode}', (
        tester,
      ) async {
        final repository = FakeAuthRepository();
        addTearDown(repository.dispose);
        await pumpCarCareApp(tester, repository: repository, locale: locale);
        await tester.tap(find.byKey(const Key('auth.submit')));
        await tester.pumpAndSettle();
        expect(find.text(l10n.validationEmailRequired), findsOneWidget);
      });

      testWidgets('reset email is requested in ${locale.languageCode}', (
        tester,
      ) async {
        final repository = FakeAuthRepository();
        addTearDown(repository.dispose);
        await pumpCarCareApp(tester, repository: repository, locale: locale);
        await tester.enterText(
          find.byKey(const Key('auth.email')),
          'noa@example.com',
        );
        await tester.tap(find.byKey(const Key('auth.forgotPassword')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('reset.send')));
        await tester.pumpAndSettle();
        expect(repository.lastResetLanguageCode, locale.languageCode);
        expect(find.text(l10n.resetConfirmation), findsOneWidget);
      });
    });
  }

  testWidgets('an unsupported locale falls back to Hebrew (§12)', (
    tester,
  ) async {
    final repository = FakeAuthRepository();
    addTearDown(repository.dispose);
    final he = await l10nFor(const Locale('he'));
    await pumpCarCareApp(
      tester,
      repository: repository,
      locale: const Locale('fr'),
    );

    expect(find.text(he.authSignInTitle), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(AuthScreen))),
      TextDirection.rtl,
    );
  });
}
