// Design System V1: tokens, contrast, typography and Light/Dark/System
// appearance with persistence.
// Traceability: PRD NFR-07 (contrast, labels), NFR-17 (he/en);
// Design System V1 §2–§4, §10.
import 'dart:math' as math;

import 'package:car_care/app/appearance/theme_preference.dart';
import 'package:car_care/app/theme.dart';
import 'package:car_care/app/theme_tokens.dart';
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/navigation.dart';
import '../helpers/pump_app.dart';

double _luminance(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  const he = Locale('he');
  const en = Locale('en');

  group('brand palette', () {
    test('uses exactly the approved brand colours', () {
      expect(BrandColors.midnightNavy, const Color(0xFF0D1B2A));
      expect(BrandColors.deepBlue, const Color(0xFF1B3B6F));
      expect(BrandColors.electricBlue, const Color(0xFF2563EB));
      expect(BrandColors.lightBlue, const Color(0xFFEAF2FF));
      expect(BrandColors.white, const Color(0xFFFFFFFF));
    });

    test('light mode uses the soft grey canvas, dark mode the near-black '
        'one; the main action colour is Electric Blue', () {
      expect(
        AppTheme.light(he).scaffoldBackgroundColor,
        const Color(0xFFF6F7F9),
      );
      expect(AppTheme.light(he).colorScheme.primary, BrandColors.electricBlue);
      expect(
        AppTheme.dark(he).scaffoldBackgroundColor,
        const Color(0xFF090C11),
      );
    });
  });

  group('contrast (WCAG AA, NFR-07)', () {
    for (final (name, theme) in [
      ('light', AppTheme.light(he)),
      ('dark', AppTheme.dark(he)),
    ]) {
      final s = theme.colorScheme;
      final t = theme.extension<AppColorTokens>()!;
      final bg = theme.scaffoldBackgroundColor;

      final textPairs = <String, (Color, Color)>{
        'text on background': (s.onSurface, bg),
        'text on surface': (s.onSurface, s.surface),
        'muted text on background': (s.onSurfaceVariant, bg),
        'muted text on surface': (s.onSurfaceVariant, s.surface),
        'links on background': (s.primary, bg),
        'links on surface': (s.primary, s.surface),
        'error on surface': (s.error, s.surface),
        'error banner': (s.onErrorContainer, s.errorContainer),
        'success banner': (t.onSuccessContainer, t.successContainer),
        'info banner': (t.onInfoContainer, t.infoContainer),
        'button text': (BrandColors.white, BrandColors.electricBlue),
        'hero title (top)': (t.heroForeground, t.heroStart),
        'hero title (bottom)': (t.heroForeground, t.heroEnd),
        'hero subtitle': (t.heroMuted, t.heroEnd),
      };
      for (final MapEntry(key: label, value: (fg, back)) in textPairs.entries) {
        test('$name: $label >= 4.5:1', () {
          expect(contrast(fg, back), greaterThanOrEqualTo(4.5));
        });
      }

      test('$name: input borders and focus ring >= 3:1', () {
        expect(contrast(s.outline, s.surface), greaterThanOrEqualTo(3));
        expect(contrast(t.focusRing, bg), greaterThanOrEqualTo(3));
        expect(contrast(s.primary, s.surface), greaterThanOrEqualTo(3));
      });
    }
  });

  group('typography', () {
    test('Hebrew uses Heebo, English uses Inter, each with the other as '
        'fallback', () {
      for (final (locale, family, fallback) in [
        (he, 'Heebo', 'Inter'),
        (en, 'Inter', 'Heebo'),
      ]) {
        for (final theme in [AppTheme.light(locale), AppTheme.dark(locale)]) {
          final body = theme.textTheme.bodyLarge!;
          expect(body.fontFamily, family);
          expect(body.fontFamilyFallback, contains(fallback));
          expect(theme.textTheme.labelLarge!.fontFamily, family);
        }
      }
    });

    test('buttons and inputs meet the 48 dp / 16 dp radius rules', () {
      final theme = AppTheme.light(he);
      final filled = theme.filledButtonTheme.style!;
      expect(filled.minimumSize!.resolve({})!.height, greaterThanOrEqualTo(48));
      final border = theme.inputDecorationTheme.border! as OutlineInputBorder;
      expect(border.borderRadius.topLeft.x, AppRadii.input);
      expect(AppRadii.card, 16);
    });

    test('focused buttons get a visible focus ring', () {
      final theme = AppTheme.light(he);
      final side = theme.filledButtonTheme.style!.side!;
      expect(side.resolve({WidgetState.focused})!.width, greaterThan(0));
      expect(side.resolve({}), isNull);
    });
  });

  group('ThemeController', () {
    test('defaults to System', () {
      final c = ThemeController(InMemoryThemePreferenceStore());
      expect(c.preference, ThemePreference.system);
      expect(c.themeMode, ThemeMode.system);
    });

    test('persists the choice with shared_preferences and restores it on '
        'the next start', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = ThemeController(SharedPreferencesThemePreferenceStore(prefs));
      await c.setPreference(ThemePreference.dark);
      expect(
        prefs.getString(SharedPreferencesThemePreferenceStore.storageKey),
        'dark',
      );

      final restarted = ThemeController(
        SharedPreferencesThemePreferenceStore(prefs),
      );
      expect(restarted.preference, ThemePreference.dark);
    });

    test('an unknown stored value falls back to System', () async {
      SharedPreferences.setMockInitialValues({
        SharedPreferencesThemePreferenceStore.storageKey: 'purple',
      });
      final prefs = await SharedPreferences.getInstance();
      final c = ThemeController(SharedPreferencesThemePreferenceStore(prefs));
      expect(c.preference, ThemePreference.system);
    });

    test('a failed write keeps the selected appearance', () async {
      final c = ThemeController(_FailingStore());
      await c.setPreference(ThemePreference.light);
      expect(c.preference, ThemePreference.light);
    });
  });

  group('appearance selector', () {
    late AppLocalizations l10n;
    setUpAll(() async => l10n = await l10nFor(he));

    Future<ThemeController> pump(WidgetTester tester, {AuthUser? user}) async {
      final repository = FakeAuthRepository(initialUser: user);
      addTearDown(repository.dispose);
      final controller = ThemeController(InMemoryThemePreferenceStore());
      await pumpCarCareApp(
        tester,
        repository: repository,
        themeController: controller,
      );
      return controller;
    }

    Future<void> choose(WidgetTester tester, ThemePreference p) async {
      await tester.tap(find.byKey(const Key('appearance.button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('appearance.option.${p.name}')));
      await tester.pumpAndSettle();
    }

    Brightness brightness(WidgetTester tester) =>
        Theme.of(tester.element(find.byType(Scaffold).first)).brightness;

    testWidgets('on SCR-01: System follows the device, Light and Dark '
        'override it', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final controller = await pump(tester);

      expect(controller.preference, ThemePreference.system);
      expect(brightness(tester), Brightness.dark);

      await choose(tester, ThemePreference.light);
      expect(controller.preference, ThemePreference.light);
      expect(brightness(tester), Brightness.light);

      await choose(tester, ThemePreference.dark);
      expect(brightness(tester), Brightness.dark);

      await choose(tester, ThemePreference.system);
      expect(brightness(tester), Brightness.dark);
    });

    testWidgets('is available in My account', (tester) async {
      final controller = await pump(tester, user: const AuthUser(uid: 'u'));
      await openFromNav(tester, 'accountSettings');
      await tester.ensureVisible(find.byKey(const Key('appearance.button')));
      await choose(tester, ThemePreference.dark);
      expect(controller.preference, ThemePreference.dark);
      expect(brightness(tester), Brightness.dark);
    });

    testWidgets('its label names the current choice and the menu offers all '
        'three options', (tester) async {
      await pump(tester);
      final button = find.byKey(const Key('appearance.button'));
      expect(
        find.descendant(
          of: button,
          matching: find.byTooltip(
            l10n.appearanceTooltip(l10n.appearanceSystem),
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text(l10n.appearanceSystem), findsOneWidget);
      expect(find.text(l10n.appearanceLight), findsOneWidget);
      expect(find.text(l10n.appearanceDark), findsOneWidget);
    });
  });
}

class _FailingStore implements ThemePreferenceStore {
  @override
  ThemePreference? read() => null;

  @override
  Future<void> write(ThemePreference preference) =>
      Future.error(StateError('disk full'));
}
