// Widget tests for SCR-01.
// Traceability: PRD FR-001 / US-01 AC-1, AC-2; FR-002 / AC-3; FR-032 / AC-6;
// NFR-07, NFR-09, NFR-10, NFR-12; wireframe W-01.
import 'dart:async';

import 'package:car_care/features/auth/domain/auth_failure.dart';
import 'package:car_care/features/dashboard/presentation/dashboard_empty_screen.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:car_care/shared/brand/car_care_logo.dart';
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

  testWidgets('shows all SCR-01 elements in sign-in mode (split design, '
      'no tabs)', (tester) async {
    await pumpCarCareApp(tester, repository: repository);

    // Hero: logo (announced as "CarCare"), welcome title and subtitle.
    expect(find.bySemanticsLabel(he.appTitle), findsOneWidget);
    expect(find.text(he.authSignInTitle), findsOneWidget);
    expect(find.text(he.authSignInSubtitle), findsOneWidget);
    expect(find.byKey(const Key('appearance.button')), findsOneWidget);
    // Design System V1: no tabs.
    expect(find.byType(SegmentedButton<Object>), findsNothing);
    expect(find.byType(TabBar), findsNothing);
    // Form (W-01 elements).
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

  testWidgets('the bottom link switches between Sign in and Register, '
      'including the hero title', (tester) async {
    await pumpCarCareApp(tester, repository: repository);

    await switchToRegister(tester);
    expect(find.text(he.authRegisterTitle), findsWidgets);
    expect(find.text(he.authRegisterSubtitle), findsOneWidget);
    expect(
      find.widgetWithText(FilledButton, he.authRegisterButton),
      findsOneWidget,
    );
    expect(find.text(he.authHaveAccountPrompt), findsOneWidget);
    // Forgot-password belongs to sign-in mode only (W-01).
    expect(find.byKey(const Key('auth.forgotPassword')), findsNothing);

    await tester.tap(find.byKey(const Key('auth.switchMode')));
    await tester.pumpAndSettle();
    expect(find.text(he.authSignInTitle), findsOneWidget);
    expect(
      find.widgetWithText(FilledButton, he.authSignInButton),
      findsOneWidget,
    );
  });

  testWidgets('KI-1: switching mode keeps the typed email and password and '
      'clears old validation messages', (tester) async {
    await pumpCarCareApp(tester, repository: repository);
    await tester.enterText(email, 'not-an-email');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text(he.validationEmailInvalid), findsOneWidget);

    await tester.enterText(email, 'noa@example.com');
    await tester.enterText(password, 'secret1');
    await switchToRegister(tester);

    String textOf(Finder field) => tester
        .widget<EditableText>(
          find.descendant(of: field, matching: find.byType(EditableText)),
        )
        .controller
        .text;
    expect(textOf(email), 'noa@example.com');
    expect(textOf(password), 'secret1');
    expect(find.text(he.validationEmailInvalid), findsNothing);
  });

  testWidgets('KI-2: resubmitting after a field-level server error sends a '
      'new request', (tester) async {
    repository.registerFailure = AuthFailure.weakPassword;
    await pumpCarCareApp(tester, repository: repository);
    await switchToRegister(tester);
    await fillAndSubmit(tester, 'noa@example.com', 'secret1');
    expect(find.text(he.errorWeakPassword), findsOneWidget);

    repository.registerFailure = null;
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repository.registerCalls, 2);
    expect(find.byType(DashboardEmptyScreen), findsOneWidget);
  });

  testWidgets('KI-2: a repeated server error is shown again, never silently '
      'dropped', (tester) async {
    repository.registeredEmails.add('noa@example.com');
    await pumpCarCareApp(tester, repository: repository);
    await switchToRegister(tester);
    await fillAndSubmit(tester, 'noa@example.com', 'secret1');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repository.registerCalls, 2);
    expect(find.text(he.errorEmailAlreadyInUse), findsOneWidget);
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

  testWidgets('the decorative hero car has no speed lines, so nothing '
      'crosses the English subtitle', (tester) async {
    await pumpCarCareApp(
      tester,
      repository: repository,
      locale: const Locale('en'),
    );
    final car = tester.widget<CarSymbol>(find.byKey(const Key('auth.heroCar')));
    expect(car.showSpeedLines, isFalse);
    // The logo keeps its speed lines (brand identity).
    final logoCar = tester.widget<CarSymbol>(
      find.descendant(
        of: find.byType(CarCareLogo),
        matching: find.byType(CarSymbol),
      ),
    );
    expect(logoCar.showSpeedLines, isTrue);
  });

  group('validation feedback while typing', () {
    testWidgets('no field error is shown while typing before the first '
        'submit', (tester) async {
      await pumpCarCareApp(tester, repository: repository);
      await tester.enterText(email, 'noa@');
      await tester.enterText(password, '1');
      await tester.pump();
      expect(find.text(he.validationEmailInvalid), findsNothing);
      expect(find.text(he.validationPasswordRequired), findsNothing);
    });

    testWidgets('after a failed submit, an error updates and clears as the '
        'user types, without resubmitting', (tester) async {
      await pumpCarCareApp(tester, repository: repository);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text(he.validationEmailRequired), findsOneWidget);
      expect(find.text(he.validationPasswordRequired), findsOneWidget);

      // Still invalid: the message changes to the current problem.
      await tester.enterText(email, 'noa@');
      await tester.pump();
      expect(find.text(he.validationEmailRequired), findsNothing);
      expect(find.text(he.validationEmailInvalid), findsOneWidget);

      // Fixed: the message disappears. The untouched field keeps its error.
      await tester.enterText(email, 'noa@example.com');
      await tester.pump();
      expect(find.text(he.validationEmailInvalid), findsNothing);
      expect(find.text(he.validationPasswordRequired), findsOneWidget);

      await tester.enterText(password, 'secret1');
      await tester.pump();
      expect(find.text(he.validationPasswordRequired), findsNothing);
      expect(repository.signInCalls, 0);
    });

    testWidgets('validation still blocks submitting invalid input after '
        'live re-validation', (tester) async {
      await pumpCarCareApp(tester, repository: repository);
      await switchToRegister(tester);
      await fillAndSubmit(tester, 'noa@example.com', '123');
      expect(find.text(he.validationPasswordTooShort(6)), findsOneWidget);

      await tester.enterText(password, '1234');
      await tester.pump();
      expect(find.text(he.validationPasswordTooShort(6)), findsOneWidget);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(repository.registerCalls, 0);

      await tester.enterText(password, '123456');
      await tester.pump();
      expect(find.text(he.validationPasswordTooShort(6)), findsNothing);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(repository.registerCalls, 1);
    });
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
      find.descendant(
        of: find.byKey(const Key('dashboard.addVehicle')),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );
    expect(find.text(he.dashboardAddVehicle), findsOneWidget);
    expect(addVehicle.onPressed, isNull);
    // The disabled state is explained, not only shown (NFR-07).
    expect(find.text(he.dashboardAddVehicleComingSoon), findsOneWidget);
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
