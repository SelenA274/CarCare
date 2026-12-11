// Navigation tests. Traceability: PRD §4 (visitor sees only SCR-01),
// Figure 4 (signed in? -> SCR-02), US-01 AC-1, Milestone 1 "navigation".
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/features/auth/presentation/auth_screen.dart';
import 'package:car_care/features/dashboard/presentation/dashboard_empty_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/pump_app.dart';

void main() {
  testWidgets('a visitor who is not signed in sees only SCR-01', (
    tester,
  ) async {
    final repository = FakeAuthRepository();
    addTearDown(repository.dispose);
    await pumpCarCareApp(tester, repository: repository);

    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.byType(DashboardEmptyScreen), findsNothing);
  });

  testWidgets('a restored session opens SCR-02 directly', (tester) async {
    final repository = FakeAuthRepository(
      initialUser: const AuthUser(uid: 'u1'),
    );
    addTearDown(repository.dispose);
    await pumpCarCareApp(tester, repository: repository);

    expect(find.byType(DashboardEmptyScreen), findsOneWidget);
    expect(find.byType(AuthScreen), findsNothing);
  });

  testWidgets('signing in navigates from SCR-01 to SCR-02', (tester) async {
    final repository = FakeAuthRepository();
    addTearDown(repository.dispose);
    await pumpCarCareApp(tester, repository: repository);

    await tester.enterText(
      find.byKey(const Key('auth.email')),
      'noa@example.com',
    );
    await tester.enterText(find.byKey(const Key('auth.password')), 'secret1');
    await tester.tap(find.byKey(const Key('auth.submit')));
    await tester.pumpAndSettle();

    expect(find.byType(DashboardEmptyScreen), findsOneWidget);
    expect(find.byType(AuthScreen), findsNothing);
  });

  testWidgets('an auth-state error falls back to SCR-01, never to data', (
    tester,
  ) async {
    await pumpCarCareApp(tester, repository: _ErroringAuthRepository());
    expect(find.byType(AuthScreen), findsOneWidget);
  });
}

class _ErroringAuthRepository extends FakeAuthRepository {
  @override
  Stream<AuthUser?> authStateChanges() => Stream.error(StateError('boom'));
}
