// Forgot-password screen (Design System V1; was a dialog in Phase 1).
// Traceability: PRD FR-003 / US-01 AC-4 (neutral confirmation), FR-032.
import 'package:car_care/features/auth/domain/auth_failure.dart';
import 'package:car_care/features/auth/presentation/auth_screen.dart';
import 'package:car_care/features/auth/presentation/forgot_password_screen.dart';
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

  Future<void> openScreen(WidgetTester tester, {String typedEmail = ''}) async {
    await pumpCarCareApp(tester, repository: repository);
    if (typedEmail.isNotEmpty) {
      await tester.enterText(find.byKey(const Key('auth.email')), typedEmail);
    }
    await tester.tap(find.byKey(const Key('auth.forgotPassword')));
    await tester.pumpAndSettle();
  }

  Future<void> tapAndSettle(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('opens as its own screen and prefills the email typed on '
      'SCR-01', (tester) async {
    await openScreen(tester, typedEmail: 'noa@example.com');
    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    expect(find.text(he.resetTitle), findsOneWidget);
    expect(find.text(he.resetDescription), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('reset.email')),
        matching: find.text('noa@example.com'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('validates the email before sending', (tester) async {
    await openScreen(tester);
    await tapAndSettle(tester, 'reset.send');
    expect(find.text(he.validationEmailRequired), findsOneWidget);
    expect(repository.resetCalls, 0);
  });

  testWidgets('shows a neutral success confirmation, sends in the UI '
      'language and returns to sign-in (US-01 AC-4)', (tester) async {
    await openScreen(tester, typedEmail: 'unknown@example.com');
    await tapAndSettle(tester, 'reset.send');

    expect(find.byKey(const Key('reset.confirmation')), findsOneWidget);
    expect(find.text(he.resetConfirmation), findsOneWidget);
    expect(repository.lastResetLanguageCode, 'he');

    // The header now describes the next step, not the old instructions.
    expect(find.text(he.resetSentTitle), findsOneWidget);
    expect(find.text(he.resetSentDescription), findsOneWidget);
    expect(find.text(he.resetTitle), findsNothing);
    expect(find.text(he.resetDescription), findsNothing);

    await tapAndSettle(tester, 'reset.backToSignIn');
    expect(find.byType(ForgotPasswordScreen), findsNothing);
    expect(find.byType(AuthScreen), findsOneWidget);
  });

  testWidgets('network failure shows a message and allows retry (FR-032)', (
    tester,
  ) async {
    repository.resetFailure = AuthFailure.network;
    await openScreen(tester, typedEmail: 'noa@example.com');
    await tapAndSettle(tester, 'reset.send');

    expect(find.text(he.errorNetwork), findsOneWidget);
    expect(find.byKey(const Key('reset.confirmation')), findsNothing);
    // A failed request keeps the original instructions.
    expect(find.text(he.resetTitle), findsOneWidget);
    expect(find.text(he.resetSentTitle), findsNothing);

    repository.resetFailure = null;
    await tapAndSettle(tester, 'reset.send');
    expect(find.byKey(const Key('reset.confirmation')), findsOneWidget);
    expect(repository.resetCalls, 2);
  });

  testWidgets('editing the email clears a shown error', (tester) async {
    repository.resetFailure = AuthFailure.network;
    await openScreen(tester, typedEmail: 'noa@example.com');
    await tapAndSettle(tester, 'reset.send');
    expect(find.byKey(const Key('reset.error')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('reset.email')), 'noa@ex.com');
    await tester.pump();
    expect(find.byKey(const Key('reset.error')), findsNothing);
  });

  testWidgets('"Back to sign in" returns without sending', (tester) async {
    await openScreen(tester, typedEmail: 'noa@example.com');
    await tapAndSettle(tester, 'reset.backToSignIn');
    expect(find.byType(AuthScreen), findsOneWidget);
    expect(repository.resetCalls, 0);
  });

  testWidgets('the header back button returns to sign-in and has an '
      'accessible label', (tester) async {
    await openScreen(tester);
    final back = find.byKey(const Key('reset.back'));
    expect(back, findsOneWidget);
    final tooltip = tester.widget<Tooltip>(
      find.descendant(of: back, matching: find.byType(Tooltip)),
    );
    expect(tooltip.message, isNotEmpty);

    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.byType(ForgotPasswordScreen), findsNothing);
  });
}
