// Layout of the Maintenance Log, Fuel Log and Expenses screens on small
// and large phones, in Hebrew (RTL) and English (LTR), with 1x and 2x text
// and with data, and accessibility guidelines on the main screens.
// Traceability: NFR-17 (RTL/LTR), Design System V1, GAR-NFR-04 pattern.
import 'package:car_care/app/appearance/theme_preference.dart';
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/features/expenses/domain/expense.dart';
import 'package:car_care/features/fuel/domain/charging_record.dart';
import 'package:car_care/features/fuel/domain/fuel_record.dart';
import 'package:car_care/features/maintenance/domain/maintenance_record.dart';
import 'package:car_care/shared/formatting/calendar_date.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/fake_record_repositories.dart';
import '../helpers/fake_vehicle_repository.dart';
import '../helpers/navigation.dart';
import '../helpers/pump_app.dart';

enum _Screen {
  dashboard,
  electricDashboard,
  electricFuelLog,
  plugInFuelLog,
  plugInDashboard,
  plugInChargingTab,
  chargingForm,
  chargingFormNoTariff,
  tariffDialog,
  maintenanceHistory,
  maintenanceForm,
  maintenanceDetails,
  fuelLog,
  fuelForm,
  expenses,
  expenseForm,
}

Future<void> _open(
  WidgetTester tester,
  _Screen screen, {
  required Locale locale,
  required ThemePreference theme,
  required Size size,
  required double textScale,
}) async {
  final today = CalendarDate.today();
  final auth = FakeAuthRepository(initialUser: const AuthUser(uid: 'u1'));
  final vehicles = FakeVehicleRepository(
    initial: [
      testVehicle(
        id: 'v1',
        make: 'Mercedes-Benz',
        model: 'GLE 350 de 4MATIC Coupé',
        vehicleType: switch (screen) {
          _Screen.electricDashboard ||
          _Screen.electricFuelLog ||
          _Screen.chargingForm ||
          _Screen.chargingFormNoTariff ||
          _Screen.tariffDialog => VehicleType.electric,
          _Screen.plugInFuelLog ||
          _Screen.plugInDashboard ||
          _Screen.plugInChargingTab => VehicleType.plugInHybrid,
          _ => VehicleType.petrol,
        },
        powertrain: screen.name.startsWith('plugIn')
            ? Powertrain.electricDiesel
            : null,
        batteryCapacityKwh: screen == _Screen.electricFuelLog ? 999.9 : null,
        createdAt: DateTime(2025),
      ),
    ],
  );
  final maintenance = FakeMaintenanceRepository()
    ..seed(
      'u1',
      MaintenanceRecord(
        id: 'm1',
        vehicleId: 'v1',
        details: MaintenanceDetails(
          type: MaintenanceEventType.partReplacement,
          date: today,
          odometerKm: 1999999,
          description: 'Front and rear brake pads, discs and fluid ' * 4,
          costAgorot: 99999999,
        ),
      ),
    );
  final fuel = FakeFuelRepository();
  for (final (i, odo, full) in [
    (1, 1000000, true),
    (2, 1000400, false),
    (3, 1000900, true),
    (4, 1001500, true),
  ]) {
    fuel.seed(
      'u1',
      FuelRecord(
        id: 'f$i',
        vehicleId: 'v1',
        details: FuelDetails(
          refueledAt: today.subtract(Duration(days: 10 - i)),
          liters: 999.99,
          amountAgorot: 99999999,
          odometerKm: odo,
          fullTank: full,
        ),
      ),
    );
  }
  final charging = FakeChargingRepository();
  if (screen != _Screen.dashboard && screen != _Screen.fuelLog) {
    for (final (i, odo) in [(1, 1002000), (2, 1002400), (3, 1002900)]) {
      charging.seed(
        'u1',
        ChargingRecord(
          id: 'c$i',
          vehicleId: 'v1',
          details: ChargingDetails(
            chargedAt: today.subtract(Duration(days: 5 - i)),
            energyKwh: 999.99,
            location: ChargingLocation.values[i - 1],
            amountAgorot: 99999999,
            odometerKm: odo,
            batteryBefore: i,
            batteryAfter: 100,
            odometerDecreaseConfirmed:
                i == 1 && screen == _Screen.plugInChargingTab,
          ),
        ),
      );
    }
  }
  final expenses = FakeExpenseRepository();
  for (final c in ExpenseCategory.values) {
    expenses.seed(
      'u1',
      Expense(
        id: 'e${c.name}',
        vehicleId: 'v1',
        details: ExpenseDetails(
          amountAgorot: 99999999,
          date: today,
          category: c,
          note: 'A long note about this expense, up to 100 chars long',
        ),
      ),
    );
  }
  addTearDown(auth.dispose);
  addTearDown(vehicles.dispose);
  await pumpCarCareApp(
    tester,
    repository: auth,
    garageServices: fakeGarageServices(
      vehicles: vehicles,
      maintenance: maintenance,
      fuel: fuel,
      charging: charging,
      settings: FakeUserSettings(
        homeTariff: screen == _Screen.chargingForm ? 6402 : null,
      ),
      expenses: expenses,
    ),
    locale: locale,
    theme: theme,
    size: size,
    textScale: textScale,
  );

  Future<void> tap(String key) async {
    final finder = find.byKey(Key(key));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  switch (screen) {
    case _Screen.dashboard ||
        _Screen.electricDashboard ||
        _Screen.plugInDashboard:
      break;
    case _Screen.electricFuelLog:
      await openFromNav(tester, 'myCar.fuel');
    case _Screen.maintenanceHistory:
      await openFromNav(tester, 'myCar.maintenance');
    case _Screen.maintenanceForm:
      await openFromNav(tester, 'add.maintenance');
    case _Screen.maintenanceDetails:
      await openFromNav(tester, 'myCar.maintenance');
      await tap('maintenance.record.m1');
    case _Screen.fuelLog || _Screen.plugInFuelLog:
      await openFromNav(tester, 'myCar.fuel');
    case _Screen.plugInChargingTab:
      await openFromNav(tester, 'myCar.fuel');
      await tap('fuel.tab.charging');
    case _Screen.chargingForm ||
        _Screen.chargingFormNoTariff ||
        _Screen.tariffDialog:
      await openFromNav(tester, 'dashboard.addCharging');
      await tester.enterText(
        find.byKey(const Key('chargingForm.energy')),
        '999.99',
      );
      await tap('chargingForm.location');
      final l10n = await l10nFor(locale);
      await tester.tap(find.text(l10n.chargingLocationHome).last);
      await tester.pumpAndSettle();
      // Every error message shown too.
      await tap('chargingForm.save');
      if (screen == _Screen.tariffDialog) {
        await tap('chargingForm.setTariff');
        await tap('homeTariff.save');
      }
    case _Screen.fuelForm:
      await openFromNav(tester, 'dashboard.addFuel');
    case _Screen.expenses:
      await openFromNav(tester, 'myCar.expenses');
    case _Screen.expenseForm:
      await openFromNav(tester, 'add.expense');
  }
}

void main() {
  const sizes = {'small': PhoneSizes.small, 'large': PhoneSizes.large};

  group('no overflow on the record screens', () {
    for (final screen in _Screen.values) {
      for (final MapEntry(key: sizeName, value: size) in sizes.entries) {
        for (final locale in const [Locale('he'), Locale('en')]) {
          for (final scale in const [1.0, 2.0]) {
            final theme = scale == 1.0
                ? ThemePreference.light
                : ThemePreference.dark;
            testWidgets('${screen.name} $sizeName ${locale.languageCode} '
                'x$scale', (tester) async {
              await _open(
                tester,
                screen,
                locale: locale,
                theme: theme,
                size: size,
                textScale: scale,
              );
              expect(tester.takeException(), isNull);
              // Scroll through the whole screen; overflow anywhere fails.
              final scrollable = find.byType(Scrollable);
              if (scrollable.evaluate().isNotEmpty) {
                await tester.drag(scrollable.first, const Offset(0, -20000));
                await tester.pumpAndSettle();
              }
              expect(tester.takeException(), isNull);
            });
          }
        }
      }
    }
  });

  group('accessibility guidelines', () {
    for (final screen in [
      _Screen.dashboard,
      _Screen.electricDashboard,
      _Screen.electricFuelLog,
      _Screen.plugInDashboard,
      _Screen.plugInChargingTab,
      _Screen.chargingForm,
      _Screen.chargingFormNoTariff,
      _Screen.maintenanceHistory,
      _Screen.fuelLog,
      _Screen.expenses,
      _Screen.expenseForm,
    ]) {
      for (final locale in const [Locale('he'), Locale('en')]) {
        testWidgets('${screen.name} ${locale.languageCode}', (tester) async {
          final handle = tester.ensureSemantics();
          await _open(
            tester,
            screen,
            locale: locale,
            theme: ThemePreference.light,
            size: PhoneSizes.standard,
            textScale: 1,
          );
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          handle.dispose();
        });
      }
    }
  });
}
