// Traceability: PRD FR-003 / US-01 AC-4 (neutral confirmation), FR-032.
import 'package:car_care/features/auth/domain/auth_failure.dart';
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

  Future<void> openDialog(WidgetTester tester, {String typedEmail = ''}) async {
    await pumpCarCareApp(tester, repository: repository);
    if (typedEmail.isNotEmpty) {
      await tester.enterText(find.byKey(const Key('auth.email')), typedEmail);
    }
    await tester.tap(find.byKey(const Key('auth.forgotPassword')));
    await tester.pumpAndSettle();
  }

  testWidgets('prefills the email typed on SCR-01', (tester) async {
    await openDialog(tester, typedEmail: 'noa@example.com');
    expect(find.text(he.resetTitle), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('reset.email')),
        matching: find.text('noa@example.com'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('validates the email before sending', (tester) async {
    await openDialog(tester);
    await tester.tap(find.byKey(const Key('reset.send')));
    await tester.pumpAndSettle();
    expect(find.text(he.validationEmailRequired), findsOneWidget);
    expect(repository.resetCalls, 0);
  });

  testWidgets('shows a neutral confirmation and sends in the UI language '
      '(US-01 AC-4)', (tester) async {
    await openDialog(tester, typedEmail: 'unknown@example.com');
    await tester.tap(find.byKey(const Key('reset.send')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('reset.confirmation')), findsOneWidget);
    expect(find.text(he.resetConfirmation), findsOneWidget);
    expect(repository.lastResetLanguageCode, 'he');

    await tester.tap(find.byKey(const Key('reset.close')));
    await tester.pumpAndSettle();
    expect(find.text(he.resetTitle), findsNothing);
  });

  testWidgets('network failure shows a message and allows retry (FR-032)', (
    tester,
  ) async {
    repository.resetFailure = AuthFailure.network;
    await openDialog(tester, typedEmail: 'noa@example.com');
    await tester.tap(find.byKey(const Key('reset.send')));
    await tester.pumpAndSettle();

    expect(find.text(he.errorNetwork), findsOneWidget);
    expect(find.byKey(const Key('reset.confirmation')), findsNothing);

    repository.resetFailure = null;
    await tester.tap(find.byKey(const Key('reset.send')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reset.confirmation')), findsOneWidget);
    expect(repository.resetCalls, 2);
  });
}
