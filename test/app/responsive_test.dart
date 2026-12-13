// Responsive layout, keyboard, text scaling and accessibility of every
// Phase 1 screen, in both languages and both themes.
// Traceability: PRD NFR-07, NFR-17; Design System V1 §8–§10.
import 'package:car_care/app/appearance/theme_preference.dart';
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/features/auth/presentation/forgot_password_screen.dart';
import 'package:car_care/features/dashboard/presentation/dashboard_empty_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/pump_app.dart';

enum _Screen { signIn, register, forgotPassword, emptyState }

Future<void> _open(
  WidgetTester tester,
  _Screen screen, {
  required Locale locale,
  required ThemePreference theme,
  Size size = PhoneSizes.standard,
  double textScale = 1,
}) async {
  final repository = FakeAuthRepository(
    initialUser: screen == _Screen.emptyState ? const AuthUser(uid: 'u') : null,
  );
  addTearDown(repository.dispose);
  await pumpCarCareApp(
    tester,
    repository: repository,
    locale: locale,
    theme: theme,
    size: size,
    textScale: textScale,
  );
  switch (screen) {
    case _Screen.register:
      await _scrollTo(tester, find.byKey(const Key('auth.switchMode')));
      await tester.tap(find.byKey(const Key('auth.switchMode')));
      await tester.pumpAndSettle();
    case _Screen.forgotPassword:
      await _scrollTo(tester, find.byKey(const Key('auth.forgotPassword')));
      await tester.tap(find.byKey(const Key('auth.forgotPassword')));
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    case _Screen.signIn:
    case _Screen.emptyState:
      break;
  }
}

/// Scrolls the page until [target] is built and fully visible, as a user
/// would (content below the viewport is built lazily).
Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    120,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

/// The main action of each screen.
Finder _primaryAction(_Screen screen) => switch (screen) {
  _Screen.signIn || _Screen.register => find.byKey(const Key('auth.submit')),
  _Screen.forgotPassword => find.byKey(const Key('reset.send')),
  _Screen.emptyState => find.byKey(const Key('dashboard.addVehicle')),
};

void main() {
  const sizes = {
    'small': PhoneSizes.small,
    'standard': PhoneSizes.standard,
    'large': PhoneSizes.large,
  };

  group('no overflow on any screen, size, language, theme and text scale', () {
    for (final screen in _Screen.values) {
      for (final MapEntry(key: sizeName, value: size) in sizes.entries) {
        for (final locale in const [Locale('he'), Locale('en')]) {
          for (final theme in const [
            ThemePreference.light,
            ThemePreference.dark,
          ]) {
            for (final scale in const [1.0, 1.3, 2.0]) {
              testWidgets('${screen.name} $sizeName ${locale.languageCode} '
                  '${theme.name} x$scale', (tester) async {
                await _open(
                  tester,
                  screen,
                  locale: locale,
                  theme: theme,
                  size: size,
                  textScale: scale,
                );
                // Layout errors (e.g. RenderFlex overflow) surface here.
                expect(tester.takeException(), isNull);
                // The main action is reachable by scrolling.
                await _scrollTo(tester, _primaryAction(screen));
                await tester.pumpAndSettle();
                expect(tester.takeException(), isNull);
              });
            }
          }
        }
      }
    }
  });

  group('keyboard', () {
    for (final locale in const [Locale('he'), Locale('en')]) {
      testWidgets('small phone, keyboard open (${locale.languageCode}): no '
          'overflow and the form still submits', (tester) async {
        final repository = FakeAuthRepository();
        addTearDown(repository.dispose);
        await pumpCarCareApp(
          tester,
          repository: repository,
          locale: locale,
          size: PhoneSizes.small,
        );
        // Simulate a ~300 dp software keyboard.
        tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 3);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // The compact hero keeps the first field on screen without
        // scrolling while the keyboard is open.
        final email = find.byKey(const Key('auth.email'));
        expect(email, findsOneWidget);
        final visibleHeight =
            tester.view.physicalSize.height / tester.view.devicePixelRatio -
            300;
        expect(tester.getRect(email).bottom, lessThan(visibleHeight));

        await _scrollTo(tester, email);
        await tester.enterText(
          find.byKey(const Key('auth.email')),
          'noa@example.com',
        );
        await tester.enterText(find.byKey(const Key('auth.password')), 'x1');
        await _scrollTo(tester, find.byKey(const Key('auth.submit')));
        await tester.tap(find.byKey(const Key('auth.submit')));
        await tester.pumpAndSettle();
        expect(repository.signInCalls, 1);
        expect(find.byType(DashboardEmptyScreen), findsOneWidget);
      });
    }
  });

  group('accessibility guidelines (NFR-07)', () {
    for (final screen in _Screen.values) {
      for (final theme in const [ThemePreference.light, ThemePreference.dark]) {
        for (final locale in const [Locale('he'), Locale('en')]) {
          testWidgets(
            '${screen.name} ${theme.name} ${locale.languageCode}: tap '
            'targets, labels and text contrast',
            (tester) async {
              final handle = tester.ensureSemantics();
              await _open(tester, screen, locale: locale, theme: theme);
              await expectLater(
                tester,
                meetsGuideline(androidTapTargetGuideline),
              );
              await expectLater(
                tester,
                meetsGuideline(labeledTapTargetGuideline),
              );
              await expectLater(tester, meetsGuideline(textContrastGuideline));
              handle.dispose();
            },
          );
        }
      }
    }
  });
}
