// Sign-out (PRD FR-004): account menu on SCR-02, confirmation dialog,
// return to SCR-01, signing in again, and no loss of local preferences.
import 'dart:async';

import 'package:car_care/app/appearance/theme_preference.dart';
import 'package:car_care/app/shell/main_shell.dart';
import 'package:car_care/features/auth/application/sign_out_controller.dart';
import 'package:car_care/features/auth/domain/auth_failure.dart';
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/features/auth/presentation/auth_screen.dart';
import 'package:car_care/features/dashboard/presentation/dashboard_screen.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/navigation.dart';
import '../../helpers/pump_app.dart';

void main() {
  group('SignOutController', () {
    late FakeAuthRepository repository;
    setUp(
      () => repository = FakeAuthRepository(
        initialUser: const AuthUser(uid: 'u1'),
      ),
    );
    tearDown(() => repository.dispose());

    test('signs out through the repository', () async {
      final controller = SignOutController(repository);
      expect(await controller.signOut(), isTrue);
      expect(repository.signOutCalls, 1);
      expect(repository.currentUser, isNull);
      expect(controller.failure, isNull);
      expect(controller.isSigningOut, isFalse);
    });

    test('reports a failure and stays signed in', () async {
      repository.signOutFailure = AuthFailure.unknown;
      final controller = SignOutController(repository);
      expect(await controller.signOut(), isFalse);
      expect(controller.failure, AuthFailure.unknown);
      expect(repository.currentUser, isNotNull);
    });

    test('ignores a second call while one is running (NFR-09)', () async {
      repository.gate = Completer<void>();
      final controller = SignOutController(repository);
      final first = controller.signOut();
      expect(controller.isSigningOut, isTrue);
      expect(await controller.signOut(), isFalse);
      repository.gate!.complete();
      expect(await first, isTrue);
      expect(repository.signOutCalls, 1);
    });
  });

  group('dashboard sign-out', () {
    late FakeAuthRepository repository;
    late AppLocalizations he;

    setUpAll(() async => he = await l10nFor(const Locale('he')));
    setUp(
      () => repository = FakeAuthRepository(
        initialUser: const AuthUser(uid: 'u1'),
      ),
    );
    tearDown(() => repository.dispose());

    Future<void> openDialog(WidgetTester tester) async {
      await openFromNav(tester, 'accountSettings');
      final signOut = find.byKey(const Key('accountSettings.signOut'));
      await tester.scrollUntilVisible(
        signOut,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(signOut);
      await tester.pumpAndSettle();
      await tester.tap(signOut);
      await tester.pumpAndSettle();
    }

    testWidgets('My account has an accessible label and a sign-out '
        'button', (tester) async {
      await pumpCarCareApp(tester, repository: repository);
      expect(find.byTooltip(he.navAccount), findsOneWidget);

      await openFromNav(tester, 'accountSettings');
      expect(find.text(he.signOutMenuItem), findsOneWidget);
    });

    testWidgets('sign-out asks for confirmation first', (tester) async {
      await pumpCarCareApp(tester, repository: repository);
      await openDialog(tester);

      expect(find.byKey(const Key('signOut.dialog')), findsOneWidget);
      expect(find.text(he.signOutDialogTitle), findsOneWidget);
      expect(find.text(he.signOutDialogBody), findsOneWidget);
      expect(find.byKey(const Key('signOut.cancel')), findsOneWidget);
      expect(find.byKey(const Key('signOut.confirm')), findsOneWidget);
      expect(repository.signOutCalls, 0);
    });

    testWidgets('Cancel keeps the user signed in on the dashboard', (
      tester,
    ) async {
      await pumpCarCareApp(tester, repository: repository);
      await openDialog(tester);
      await tester.tap(find.byKey(const Key('signOut.cancel')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('signOut.dialog')), findsNothing);
      expect(find.byType(MainShell), findsOneWidget);
      expect(repository.signOutCalls, 0);
      expect(repository.currentUser, isNotNull);
    });

    testWidgets('dismissing the dialog (tap outside) does not sign out', (
      tester,
    ) async {
      await pumpCarCareApp(tester, repository: repository);
      await openDialog(tester);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      expect(find.byType(MainShell), findsOneWidget);
      expect(repository.signOutCalls, 0);
    });

    testWidgets('confirming signs out and returns to SCR-01; back cannot '
        'reach the dashboard', (tester) async {
      await pumpCarCareApp(tester, repository: repository);
      await openDialog(tester);
      await tester.tap(find.byKey(const Key('signOut.confirm')));
      await tester.pumpAndSettle();

      expect(repository.signOutCalls, 1);
      expect(find.byType(AuthScreen), findsOneWidget);
      expect(find.byType(DashboardScreen), findsNothing);
      expect(find.byKey(const Key('signOut.dialog')), findsNothing);

      // System back on SCR-01 must not reveal a signed-in screen.
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      expect(navigator.canPop(), isFalse);
    });

    testWidgets('signing in again after sign-out opens the dashboard', (
      tester,
    ) async {
      await pumpCarCareApp(tester, repository: repository);
      await openDialog(tester);
      await tester.tap(find.byKey(const Key('signOut.confirm')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('auth.email')),
        'noa@example.com',
      );
      await tester.enterText(find.byKey(const Key('auth.password')), 'secret1');
      await tester.tap(find.byKey(const Key('auth.submit')));
      await tester.pumpAndSettle();

      expect(repository.signInCalls, 1);
      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(find.byType(AuthScreen), findsNothing);
    });

    testWidgets('sign-out keeps the saved appearance preference', (
      tester,
    ) async {
      final store = InMemoryThemePreferenceStore(ThemePreference.dark);
      final themeController = ThemeController(store);
      await pumpCarCareApp(
        tester,
        repository: repository,
        themeController: themeController,
      );
      await openDialog(tester);
      await tester.tap(find.byKey(const Key('signOut.confirm')));
      await tester.pumpAndSettle();

      expect(find.byType(AuthScreen), findsOneWidget);
      expect(themeController.preference, ThemePreference.dark);
      expect(
        Theme.of(tester.element(find.byType(AuthScreen))).brightness,
        Brightness.dark,
      );
    });

    testWidgets('a failed sign-out shows a message and stays on the '
        'dashboard', (tester) async {
      repository.signOutFailure = AuthFailure.unknown;
      await pumpCarCareApp(tester, repository: repository);
      await openDialog(tester);
      await tester.tap(find.byKey(const Key('signOut.confirm')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('signOut.error')), findsOneWidget);
      expect(find.text(he.errorUnknown), findsOneWidget);
      expect(find.byType(MainShell), findsOneWidget);
    });

    testWidgets('losing the session closes screens pushed above the '
        'dashboard', (tester) async {
      await pumpCarCareApp(tester, repository: repository);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('signed-in detail')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('signed-in detail'), findsOneWidget);

      await repository.signOut();
      await tester.pumpAndSettle();

      expect(find.text('signed-in detail'), findsNothing);
      expect(find.byType(AuthScreen), findsOneWidget);
      expect(navigator.canPop(), isFalse);
    });

    for (final locale in const [Locale('en'), Locale('he')]) {
      for (final theme in const [ThemePreference.light, ThemePreference.dark]) {
        testWidgets('dialog in ${locale.languageCode} ${theme.name}: '
            'direction, strings and a11y guidelines', (tester) async {
          final l10n = await l10nFor(locale);
          await pumpCarCareApp(
            tester,
            repository: repository,
            locale: locale,
            theme: theme,
          );
          await openDialog(tester);

          expect(find.text(l10n.signOutDialogTitle), findsOneWidget);
          expect(
            find.descendant(
              of: find.byKey(const Key('signOut.dialog')),
              matching: find.text(l10n.signOutConfirm),
            ),
            findsOneWidget,
          );
          expect(find.text(l10n.signOutCancel), findsOneWidget);
          expect(
            Directionality.of(
              tester.element(find.byKey(const Key('signOut.dialog'))),
            ),
            locale.languageCode == 'he' ? TextDirection.rtl : TextDirection.ltr,
          );
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        });
      }
    }

    testWidgets('dialog does not overflow on a small phone with 2x text', (
      tester,
    ) async {
      await pumpCarCareApp(
        tester,
        repository: repository,
        size: PhoneSizes.small,
        textScale: 2,
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('signOut.confirm')), findsOneWidget);
    });
  });
}
