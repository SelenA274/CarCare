// Interface language: selector, immediate switch, RTL/LTR, persistence.
// Traceability: PRD §12 (Hebrew default), NFR-17 (he/en, RTL/LTR).
import 'package:car_care/app/appearance/language_preference.dart';
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/navigation.dart';
import '../helpers/pump_app.dart';

void main() {
  const he = Locale('he');
  const en = Locale('en');

  group('LanguageController', () {
    test('starts with the stored language, else the initial one', () {
      expect(
        LanguageController(
          InMemoryLanguagePreferenceStore('en'),
          initial: he,
        ).locale,
        en,
      );
      expect(
        LanguageController(
          InMemoryLanguagePreferenceStore(),
          initial: he,
        ).locale,
        he,
      );
      // An unknown stored value falls back to the initial language.
      expect(
        LanguageController(
          InMemoryLanguagePreferenceStore('fr'),
          initial: he,
        ).locale,
        he,
      );
    });

    test(
      'a change notifies and is stored; unsupported codes are ignored',
      () async {
        final store = InMemoryLanguagePreferenceStore();
        final controller = LanguageController(store, initial: he);
        var notified = 0;
        controller.addListener(() => notified++);
        await controller.setLanguage('en');
        expect(controller.locale, en);
        expect(store.read(), 'en');
        await controller.setLanguage('en');
        await controller.setLanguage('fr');
        expect(notified, 1);
        expect(controller.locale, en);
      },
    );

    test('is remembered across restarts (shared_preferences)', () async {
      SharedPreferences.setMockInitialValues({});
      final first = LanguageController(
        SharedPreferencesLanguagePreferenceStore(
          await SharedPreferences.getInstance(),
        ),
        initial: he,
      );
      await first.setLanguage('en');
      final restarted = LanguageController(
        SharedPreferencesLanguagePreferenceStore(
          await SharedPreferences.getInstance(),
        ),
        initial: he,
      );
      expect(restarted.locale, en);
    });
  });

  group('language selector', () {
    Future<void> choose(WidgetTester tester, String code) async {
      await tester.tap(find.byKey(const Key('language.button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('language.option.$code')).last);
      await tester.pumpAndSettle();
    }

    TextDirection directionOf(WidgetTester tester, Finder f) =>
        Directionality.of(tester.element(f.first));

    testWidgets('on SCR-01: switches at once, with the direction, and back', (
      tester,
    ) async {
      final store = InMemoryLanguagePreferenceStore();
      await pumpCarCareApp(
        tester,
        repository: FakeAuthRepository(),
        languageController: LanguageController(store, initial: he),
      );
      final heL10n = await l10nFor(he);
      final enL10n = await l10nFor(en);
      expect(find.text(heL10n.authSignInTitle), findsOneWidget);
      expect(
        directionOf(tester, find.text(heL10n.authSignInTitle)),
        TextDirection.rtl,
      );

      await choose(tester, 'en');
      expect(find.text(enL10n.authSignInTitle), findsOneWidget);
      expect(find.text(heL10n.authSignInTitle), findsNothing);
      expect(
        directionOf(tester, find.text(enL10n.authSignInTitle)),
        TextDirection.ltr,
      );
      expect(store.read(), 'en');

      await choose(tester, 'he');
      expect(find.text(heL10n.authSignInTitle), findsOneWidget);
      expect(
        directionOf(tester, find.text(heL10n.authSignInTitle)),
        TextDirection.rtl,
      );
      expect(store.read(), 'he');
    });

    testWidgets('on SCR-02: the dashboard and the screens opened from it '
        'follow the new language; a restart keeps it', (tester) async {
      final store = InMemoryLanguagePreferenceStore();
      final repository = FakeAuthRepository(
        initialUser: const AuthUser(uid: 'u'),
      );
      await pumpCarCareApp(
        tester,
        repository: repository,
        languageController: LanguageController(store, initial: he),
      );
      final enL10n = await l10nFor(en);
      final heL10n = await l10nFor(he);
      expect(find.text(heL10n.dashboardEmptyTitle), findsOneWidget);

      await openFromNav(tester, 'accountSettings');
      await tester.tap(find.byKey(const Key('accountSettings.language.en')));
      await tester.pumpAndSettle();
      expect(find.text(enL10n.accountSettingsTitle), findsOneWidget);
      expect(store.read(), 'en');
      await tester.tap(find.byKey(const Key('nav.home')));
      await tester.pumpAndSettle();
      expect(find.text(enL10n.dashboardEmptyTitle), findsOneWidget);
      await tester.tap(find.byKey(const Key('noVehicle.add')));
      await tester.pumpAndSettle();
      expect(find.text(enL10n.vehicleFormRequiredNote), findsWidgets);
      expect(
        directionOf(tester, find.text(enL10n.vehicleFormRequiredNote)),
        TextDirection.ltr,
      );

      // Restart: a new app with the same store starts in English.
      await tester.pumpWidget(const SizedBox());
      await pumpCarCareApp(
        tester,
        repository: repository,
        languageController: LanguageController(store, initial: he),
      );
      expect(find.text(enL10n.dashboardEmptyTitle), findsOneWidget);
    });

    testWidgets('names each language in itself, in any interface language', (
      tester,
    ) async {
      await pumpCarCareApp(
        tester,
        repository: FakeAuthRepository(),
        locale: en,
      );
      await tester.tap(find.byKey(const Key('language.button')));
      await tester.pumpAndSettle();
      expect(find.text('עברית'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
    });
  });
}
