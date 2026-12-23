// The bottom navigation (docs/architecture/navigation.md).

import 'package:car_care/app/appearance/theme_preference.dart';
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/fake_vehicle_repository.dart';
import '../helpers/navigation.dart';
import '../helpers/pump_app.dart';

Finder _key(String key) => find.byKey(Key(key));

final _toyota = testVehicle(id: 'a', make: 'Toyota', model: 'Corolla');
final _kia = testVehicle(
  id: 'b',
  make: 'Kia',
  model: 'EV6',
  vehicleType: VehicleType.electric,
  createdAt: DateTime(2025, 6, 1),
);

Future<AppLocalizations> _start(
  WidgetTester tester, {
  List<Vehicle> vehicles = const [],
  Locale locale = const Locale('he'),
  ThemePreference theme = ThemePreference.light,
  Size size = PhoneSizes.standard,
  double textScale = 1,
}) async {
  final auth = FakeAuthRepository(initialUser: const AuthUser(uid: 'u1'));
  final garage = FakeVehicleRepository(initial: vehicles);
  addTearDown(auth.dispose);
  addTearDown(garage.dispose);
  await pumpCarCareApp(
    tester,
    repository: auth,
    // No AI service: the navigation must be the same without it.
    garageServices: fakeGarageServices(vehicles: garage),
    locale: locale,
    theme: theme,
    size: size,
    textScale: textScale,
  );
  return l10nFor(locale);
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(_key(key));
  await tester.pumpAndSettle();
  await tester.tap(_key(key));
  await tester.pumpAndSettle();
}

void main() {
  group('bottom bar', () {
    for (final locale in const [Locale('he'), Locale('en')]) {
      testWidgets('${locale.languageCode}: icons only, in reading order, '
          'with Add in the centre', (tester) async {
        final l10n = await _start(tester, locale: locale);
        final names = {
          'nav.home': l10n.navHome,
          'nav.myCar': l10n.navMyCar,
          'nav.add': l10n.navAdd,
          'nav.services': l10n.navServices,
          'nav.account': l10n.navAccount,
        };
        for (final MapEntry(:key, value: name) in names.entries) {
          expect(
            find.descendant(of: _key(key), matching: find.byTooltip(name)),
            findsOneWidget,
          );
        }
        expect(
          find.descendant(of: _key('nav.bar'), matching: find.byType(Text)),
          findsNothing,
        );

        final x = [for (final k in names.keys) tester.getCenter(_key(k)).dx];
        final inOrder = [...x]..sort();
        expect(
          x,
          locale.languageCode == 'he' ? inOrder.reversed.toList() : inOrder,
        );
        expect(x[2], closeTo(PhoneSizes.standard.width / 2, 0.5));
      });
    }

    for (final theme in const [ThemePreference.light, ThemePreference.dark]) {
      testWidgets('${theme.name}: every icon stands out from its background '
          '(3:1)', (tester) async {
        await _start(tester, vehicles: [_toyota], theme: theme);
        final colors = Theme.of(tester.element(_key('nav.bar'))).colorScheme;
        double contrast(Color a, Color b) {
          final x = a.computeLuminance() + 0.05;
          final y = b.computeLuminance() + 0.05;
          return x > y ? x / y : y / x;
        }

        for (final (key, background) in [
          ('nav.add', colors.primary),
          ('nav.myCar', colors.surface),
          ('nav.services', colors.surface),
          ('nav.account', colors.surface),
        ]) {
          final icon = find.descendant(
            of: _key(key),
            matching: find.byType(Icon),
          );
          expect(
            contrast(IconTheme.of(tester.element(icon)).color!, background),
            greaterThanOrEqualTo(3),
            reason: key,
          );
        }
      });
    }

    testWidgets('the current page is announced as selected', (tester) async {
      final handle = tester.ensureSemantics();
      await _start(tester);
      await _tap(tester, 'nav.services');
      expect(
        tester.getSemantics(_key('nav.services')),
        isSemantics(isSelected: true),
      );
      expect(
        tester.getSemantics(_key('nav.home')),
        isSemantics(isSelected: false),
      );
      handle.dispose();
    });

    testWidgets('Back returns to Home before leaving the app', (tester) async {
      await _start(tester);
      await _tap(tester, 'nav.services');
      expect(_key('services.assistant'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_key('dashboard.emptyState'), findsOneWidget);
    });
  });

  group('without a vehicle', () {
    testWidgets('Home and My car offer to add one; Add explains why; '
        'Services and My account work', (tester) async {
      final l10n = await _start(tester);
      expect(_key('dashboard.emptyState'), findsOneWidget);
      expect(_key('vehicleSwitcher.open'), findsNothing);
      expect(_key('noVehicle.garage'), findsNothing);

      await _tap(tester, 'nav.myCar');
      expect(_key('myCar.emptyState'), findsOneWidget);

      await _tap(tester, 'nav.services');
      expect(_key('services.assistant'), findsOneWidget);

      await _tap(tester, 'nav.account');
      expect(_key('accountSettings.email'), findsOneWidget);

      await _tap(tester, 'nav.add');
      expect(find.text(l10n.addRecordNoVehicle), findsOneWidget);
      expect(_key('add.expense'), findsNothing);
      await _tap(tester, 'add.vehicle');
      expect(_key('vehicleForm.save'), findsOneWidget);
    });

    testWidgets('archived vehicles stay reachable', (tester) async {
      await _start(
        tester,
        vehicles: [testVehicle(id: 'c', status: VehicleStatus.archived)],
      );
      await openFromNav(tester, 'garage');
      await _tap(tester, 'garage.tabArchived');
      await _tap(tester, 'garage.vehicle.c');
      expect(_key('vehicleDetails.records'), findsOneWidget);
    });
  });

  group('with several vehicles', () {
    testWidgets('changing the vehicle applies to Home, My car and Add', (
      tester,
    ) async {
      final l10n = await _start(tester, vehicles: [_toyota, _kia]);
      expect(find.text('Toyota Corolla'), findsOneWidget);
      expect(find.text(l10n.dashboardRefuelled), findsOneWidget);

      await _tap(tester, 'vehicleSwitcher.open');
      expect(
        find.descendant(
          of: _key('vehicleSwitcher.vehicle.a'),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
      await _tap(tester, 'vehicleSwitcher.vehicle.b');
      expect(find.text('Kia EV6'), findsOneWidget);
      expect(find.text(l10n.dashboardCharged), findsOneWidget);
      expect(find.text(l10n.dashboardRefuelled), findsNothing);

      await _tap(tester, 'nav.myCar');
      expect(find.text('Kia EV6'), findsOneWidget);
      await _tap(tester, 'nav.add');
      expect(find.text(l10n.addRecordFor('Kia EV6')), findsOneWidget);
    });

    testWidgets('a vehicle can be added from the list and is then selected', (
      tester,
    ) async {
      await _start(tester, vehicles: [_toyota]);
      await _tap(tester, 'vehicleSwitcher.open');
      await _tap(tester, 'vehicleSwitcher.add');
      expect(_key('vehicleForm.save'), findsOneWidget);
    });
  });

  testWidgets('each record has one place: refuel is on Home only, the logs '
      'are in My car only', (tester) async {
    await _start(tester, vehicles: [_toyota]);
    expect(_key('dashboard.addFuel'), findsOneWidget);
    expect(_key('add.expense'), findsNothing);
    expect(_key('myCar.fuel'), findsNothing);

    await _tap(tester, 'nav.myCar');
    for (final id in [
      'details',
      'maintenance',
      'reminders',
      'fuel',
      'expenses',
    ]) {
      expect(_key('myCar.$id'), findsOneWidget, reason: id);
    }
    // Details opened from here do not repeat the links.
    await _tap(tester, 'myCar.details');
    expect(_key('vehicleDetails.odometer'), findsOneWidget);
    expect(_key('vehicleDetails.records'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await _tap(tester, 'nav.add');
    expect(
      find.descendant(of: _key('add.sheet'), matching: find.byType(ListTile)),
      findsNWidgets(3),
    );
  });

  group('no overflow and accessible', () {
    const pages = [
      'nav.home',
      'nav.myCar',
      'nav.services',
      'nav.account',
      'nav.add',
      'vehicleSwitcher.open',
    ];
    for (final page in pages) {
      for (final locale in const [Locale('he'), Locale('en')]) {
        for (final theme in const [
          ThemePreference.light,
          ThemePreference.dark,
        ]) {
          for (final scale in const [1.0, 2.0]) {
            testWidgets('$page ${locale.languageCode} ${theme.name} '
                'small x$scale', (tester) async {
              await _start(
                tester,
                vehicles: [_toyota, _kia],
                locale: locale,
                theme: theme,
                size: PhoneSizes.small,
                textScale: scale,
              );
              await _tap(tester, page);
              expect(tester.takeException(), isNull);
              await expectLater(
                tester,
                meetsGuideline(androidTapTargetGuideline),
              );
              await expectLater(
                tester,
                meetsGuideline(labeledTapTargetGuideline),
              );
              if (scale == 1) {
                await expectLater(
                  tester,
                  meetsGuideline(textContrastGuideline),
                );
              }
            });
          }
        }
      }
    }
  });
}
