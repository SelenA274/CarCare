// Widget tests for SCR-01.
// Traceability: PRD FR-001 / US-01 AC-1, AC-2; FR-002 / AC-3; FR-032 / AC-6;
// NFR-07, NFR-09, NFR-10, NFR-12; wireframe W-01.
import 'dart:async';

import 'package:car_care/features/auth/domain/auth_failure.dart';
import 'package:car_care/features/dashboard/presentation/dashboard_empty_screen.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/pump_app.dart';

void main() {
  late FakeAuthRepository repository;
  late AppLocalizations he;

  setUpAll(() async => he = await l10nFor(const Locale('he')));
  setUp(() => repository = FakeAuthRepository());
  tearDown(() => repository.dispose());

  final email = find.byKey(const Key('auth.email'));
  final password = find.byKey(const Key('auth.password'));
  final submit = find.byKey(const Key('auth.submit'));

  Future<void> switchToRegister(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('auth.switchMode')));
    await tester.pumpAndSettle();
  }

  Future<void> fillAndSubmit(WidgetTester tester, String e, String p) async {
    await tester.enterText(email, e);
    await tester.enterText(password, p);
    await tester.tap(submit);
    await tester.pumpAndSettle();
  }

  testWidgets('shows all W-01 elements in sign-in mode', (tester) async {
    await pumpCarCareApp(tester, repository: repository);

    expect(find.text(he.appTitle), findsOneWidget);
    expect(find.text(he.appTagline), findsOneWidget);
    expect(find.byKey(const Key('auth.modeTabs')), findsOneWidget);
    expect(email, findsOneWidget);
    expect(password, findsOneWidget);
    expect(find.byKey(const Key('auth.forgotPassword')), findsOneWidget);
    expect(
      find.widgetWithText(FilledButton, he.authSignInButton),
      findsOneWidget,
    );
    expect(find.text(he.authNoAccountPrompt), findsOneWidget);
    expect(find.byKey(const Key('auth.internetNotice')), findsOneWidget);
    expect(find.text(he.authInternetNotice), findsOneWidget);
  });

  testWidgets('tabs and the bottom link both switch to register mode', (
    tester,
  ) async {
    await pumpCarCareApp(tester, repository: repository);

    await tester.tap(find.text(he.authTabRegister));
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(FilledButton, he.authRegisterButton),
      findsOneWidget,
    );
    // Forgot-password belongs to sign-in mode only (W-01).
    expect(find.byKey(const Key('auth.forgotPassword')), findsNothing);

    await tester.tap(find.byKey(const Key('auth.switchMode')));
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(FilledButton, he.authSignInButton),
      findsOneWidget,
    );
  });

  testWidgets('empty submit shows field errors and calls nothing (FR-001)', (
    tester,
  ) async {
    await pumpCarCareApp(tester, repository: repository);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(find.text(he.validationEmailRequired), findsOneWidget);
    expect(find.text(he.validationPasswordRequired), findsOneWidget);
    expect(repository.signInCalls, 0);
  });

  testWidgets('register rejects an invalid email and a short password', (
    tester,
  ) async {
    await pumpCarCareApp(tester, repository: repository);
    await switchToRegister(tester);
    await fillAndSubmit(tester, 'not-an-email', '12345');

    expect(find.text(he.validationEmailInvalid), findsOneWidget);
    expect(find.text(he.validationPasswordTooShort(6)), findsOneWidget);
    expect(repository.registerCalls, 0);
  });

  testWidgets('successful registration shows SCR-02 empty state with '
      'a disabled "Add vehicle" (US-01 AC-1, D1)', (tester) async {
    await pumpCarCareApp(tester, repository: repository);
    await switchToRegister(tester);
    await fillAndSubmit(tester, 'noa@example.com', 'secret1');

    expect(find.byType(DashboardEmptyScreen), findsOneWidget);
    expect(find.text(he.dashboardEmptyTitle), findsOneWidget);
    final addVehicle = tester.widget<ButtonStyleButton>(
      find.byKey(const Key('dashboard.addVehicle')),
    );
    expect(find.text(he.dashboardAddVehicle), findsOneWidget);
    expect(addVehicle.onPressed, isNull);
    expect(repository.registerCalls, 1);
  });

  testWidgets(
    'email already in use shows a message next to the email field and '
    'creates no account (US-01 AC-2)',
    (tester) async {
      repository.registeredEmails.add('noa@example.com');
      await pumpCarCareApp(tester, repository: repository);
      await switchToRegister(tester);
      await fillAndSubmit(tester, 'noa@example.com', 'secret1');

      expect(find.text(he.errorEmailAlreadyInUse), findsOneWidget);
      expect(find.byType(DashboardEmptyScreen), findsNothing);
      expect(repository.registeredEmails, hasLength(1));
    },
  );

  testWidgets(
    'weak password from the server is shown next to the password field '
    '(US-01 AC-2)',
    (tester) async {
      repository.registerFailure = AuthFailure.weakPassword;
      await pumpCarCareApp(tester, repository: repository);
      await switchToRegister(tester);
      await fillAndSubmit(tester, 'noa@example.com', 'secret1');

      expect(find.text(he.errorWeakPassword), findsOneWidget);
    },
  );

  testWidgets('wrong credentials show one generic error (US-01 AC-3)', (
    tester,
  ) async {
    repository.signInFailure = AuthFailure.invalidCredentials;
    await pumpCarCareApp(tester, repository: repository);
    await fillAndSubmit(tester, 'noa@example.com', 'wrong');

    expect(find.byKey(const Key('auth.error')), findsOneWidget);
    expect(find.text(he.errorInvalidCredentials), findsOneWidget);
    expect(find.byType(DashboardEmptyScreen), findsNothing);
  });

  testWidgets('no network shows a network message, keeps the form, and the app '
      'stays usable (US-01 AC-6, FR-032)', (tester) async {
    repository.signInFailure = AuthFailure.network;
    await pumpCarCareApp(tester, repository: repository);
    await fillAndSubmit(tester, 'noa@example.com', 'secret1');

    expect(find.text(he.errorNetwork), findsOneWidget);
    expect(find.text('noa@example.com'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Retry succeeds once the network is back.
    repository.signInFailure = null;
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.byType(DashboardEmptyScreen), findsOneWidget);
  });

  testWidgets('editing a field clears the shown error', (tester) async {
    repository.signInFailure = AuthFailure.invalidCredentials;
    await pumpCarCareApp(tester, repository: repository);
    await fillAndSubmit(tester, 'noa@example.com', 'wrong');
    expect(find.byKey(const Key('auth.error')), findsOneWidget);

    await tester.enterText(password, 'other');
    await tester.pump();
    expect(find.byKey(const Key('auth.error')), findsNothing);
  });

  testWidgets(
    'shows a loading state, disables the form and ignores double taps '
    '(NFR-09, NFR-12)',
    (tester) async {
      repository.gate = Completer<void>();
      await pumpCarCareApp(tester, repository: repository);
      await tester.enterText(email, 'noa@example.com');
      await tester.enterText(password, 'secret1');

      await tester.tap(submit);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.descendant(of: submit, matching: find.byType(FilledButton)),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<TextField>(
              find.descendant(of: email, matching: find.byType(TextField)),
            )
            .enabled,
        isFalse,
      );

      await tester.tap(submit, warnIfMissed: false);
      await tester.pump();
      expect(repository.signInCalls, 1);

      repository.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(DashboardEmptyScreen), findsOneWidget);
    },
  );

  testWidgets('password visibility toggle has an accessible label (NFR-07)', (
    tester,
  ) async {
    await pumpCarCareApp(tester, repository: repository);
    final toggle = find.byKey(const Key('auth.password.toggle'));

    expect(find.byTooltip(he.authShowPassword), findsOneWidget);
    await tester.tap(toggle);
    await tester.pump();
    expect(find.byTooltip(he.authHidePassword), findsOneWidget);
  });

  testWidgets('email and password inputs stay left-to-right in the Hebrew UI', (
    tester,
  ) async {
    await pumpCarCareApp(tester, repository: repository);
    for (final field in [email, password]) {
      final textField = tester.widget<TextField>(
        find.descendant(of: field, matching: find.byType(TextField)),
      );
      expect(textField.textDirection, TextDirection.ltr);
    }
  });

  testWidgets('SCR-01 meets Android tap-target and label guidelines (NFR-07)', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpCarCareApp(tester, repository: repository);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  testWidgets('SCR-01 does not overflow with 2x system font size (NFR-07)', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpCarCareApp(tester, repository: repository);
    expect(tester.takeException(), isNull);
  });
}
