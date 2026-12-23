// Layout, text scaling and accessibility of the F1 screens in both
// languages and both themes.
// Traceability: GAR-NFR-04 (48 dp targets, labels, 4.5:1 contrast, font
// scaling), NFR-17 (Hebrew RTL / English LTR), Design System V1.
import 'package:car_care/app/appearance/theme_preference.dart';
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_files.dart';
import '../../helpers/fake_vehicle_repository.dart';
import '../../helpers/pump_app.dart';

enum _Screen {
  dashboard,
  list,
  archiveTab,
  form,
  hybridForm,
  electricForm,
  details,
  archivedDetails,
}

Future<void> _open(
  WidgetTester tester,
  _Screen screen, {
  required Locale locale,
  required ThemePreference theme,
  Size size = PhoneSizes.standard,
  double textScale = 1,
}) async {
  final auth = FakeAuthRepository(initialUser: const AuthUser(uid: 'u1'));
  final vehicles = FakeVehicleRepository(
    initial: [
      testVehicle(
        id: 'a',
        make: 'Mercedes-Benz',
        model: 'GLE 350 de 4MATIC Coupé',
        licensePlate: '123-45-678',
        odometerKm: 123456789,
        vehicleType: VehicleType.electric,
        batteryCapacityKwh: 999.99,
        insuranceExpiry: DateTime(2027, 12, 31),
        licenseExpiry: DateTime(2027, 9, 30),
      ),
      testVehicle(id: 'b', createdAt: DateTime(2025, 2, 1)),
      testVehicle(
        id: 'c',
        vehicleType: VehicleType.plugInHybrid,
        powertrain: Powertrain.electricDiesel,
        status: VehicleStatus.archived,
        createdAt: DateTime(2025, 3, 1),
      ),
    ],
  );
  addTearDown(auth.dispose);
  addTearDown(vehicles.dispose);
  await pumpCarCareApp(
    tester,
    repository: auth,
    garageServices: fakeGarageServices(
      vehicles: vehicles,
      picker: FakeAttachmentPicker(),
    ),
    locale: locale,
    theme: theme,
    size: size,
    textScale: textScale,
  );

  Future<void> tap(Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  switch (screen) {
    case _Screen.dashboard:
      break;
    case _Screen.list:
      await tap(find.byKey(const Key('dashboard.myVehicles')));
    case _Screen.archiveTab:
      await tap(find.byKey(const Key('dashboard.myVehicles')));
      await tap(find.byKey(const Key('garage.tabArchived')));
    case _Screen.form:
      await tap(find.byKey(const Key('dashboard.myVehicles')));
      await tap(find.byKey(const Key('garage.add')));
    case _Screen.hybridForm || _Screen.electricForm:
      await tap(find.byKey(const Key('dashboard.myVehicles')));
      await tap(find.byKey(const Key('garage.add')));
      await tap(find.byKey(const Key('vehicleForm.type')));
      final type = screen == _Screen.hybridForm
          ? VehicleType.plugInHybrid
          : VehicleType.electric;
      await tester.tap(
        find
            .byWidgetPredicate(
              (w) => w is DropdownMenuItem<VehicleType> && w.value == type,
            )
            .last,
      );
      await tester.pumpAndSettle();
      // With the validation messages, the tallest state of the form.
      await tap(find.byKey(const Key('vehicleForm.save')));
    case _Screen.details:
      await tap(find.byKey(const Key('dashboard.vehicleDetails')));
    case _Screen.archivedDetails:
      await tap(find.byKey(const Key('dashboard.myVehicles')));
      await tap(find.byKey(const Key('garage.tabArchived')));
      await tap(find.byKey(const Key('garage.vehicle.c')));
  }
}

/// The last element of each screen, which must be reachable by scrolling.
Finder _lastElement(_Screen screen) => switch (screen) {
  _Screen.dashboard => find.byKey(const Key('dashboard.vehicleDetails')),
  _Screen.list => find.byKey(const Key('garage.vehicle.b')),
  _Screen.archiveTab => find.byKey(const Key('garage.vehicle.c')),
  _Screen.form ||
  _Screen.hybridForm ||
  _Screen.electricForm => find.byKey(const Key('vehicleForm.cancel')),
  _Screen.details => find.byKey(const Key('vehicleDetails.updateOdometer')),
  _Screen.archivedDetails => find.byKey(const Key('vehicleDetails.odometer')),
};

void main() {
  const sizes = {'small': PhoneSizes.small, 'large': PhoneSizes.large};

  group('no overflow on any F1 screen, size, language, theme and scale', () {
    for (final screen in _Screen.values) {
      for (final MapEntry(key: sizeName, value: size) in sizes.entries) {
        for (final locale in const [Locale('he'), Locale('en')]) {
          for (final scale in const [1.0, 2.0]) {
            final theme = scale == 1.0
                ? ThemePreference.light
                : ThemePreference.dark;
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
              expect(tester.takeException(), isNull);
              // Lists build lazily: scroll until the last item exists.
              await tester.scrollUntilVisible(
                _lastElement(screen),
                120,
                scrollable: find
                    .byWidgetPredicate(
                      (w) =>
                          w is Scrollable &&
                          w.axisDirection == AxisDirection.down,
                    )
                    .last,
              );
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            });
          }
        }
      }
    }
  });

  group('direction follows the language (NFR-17)', () {
    for (final (locale, direction) in const [
      (Locale('he'), TextDirection.rtl),
      (Locale('en'), TextDirection.ltr),
    ]) {
      testWidgets('form is ${direction.name}; numbers stay LTR', (
        tester,
      ) async {
        await _open(
          tester,
          _Screen.form,
          locale: locale,
          theme: ThemePreference.light,
        );
        final make = find.byKey(const Key('vehicleForm.make'));
        expect(Directionality.of(tester.element(make)), direction);
        final year = tester.widget<EditableText>(
          find.descendant(
            of: find.byKey(const Key('vehicleForm.year')),
            matching: find.byType(EditableText),
          ),
        );
        expect(year.textDirection, TextDirection.ltr);
      });
    }
  });

  group('accessibility guidelines (GAR-NFR-04)', () {
    for (final screen in _Screen.values) {
      for (final theme in const [ThemePreference.light, ThemePreference.dark]) {
        for (final locale in const [Locale('he'), Locale('en')]) {
          testWidgets('${screen.name} ${theme.name} ${locale.languageCode}: '
              'tap targets, labels and text contrast', (tester) async {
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
          });
        }
      }
    }
  });
}
