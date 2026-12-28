// Charging through the real screens, backed by in-memory repositories.
// Traceability: FUEL-FR-08, 10 … 20, FUEL-AC-11 … 21, EXP-FR-07 (AC-11),
// GAR-FR-13 (AC-13, AC-15), FR-039.
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/features/expenses/domain/expense.dart';
import 'package:car_care/features/fuel/domain/charging_record.dart';
import 'package:car_care/features/fuel/domain/fuel_record.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/formatting/calendar_date.dart';
import 'package:car_care/shared/presentation/record_formats.dart';
import 'package:car_care/shared/widgets/record_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/fake_record_repositories.dart';
import '../helpers/fake_vehicle_repository.dart';
import '../helpers/navigation.dart';
import '../helpers/pump_app.dart';

final _today = CalendarDate.today();
DateTime _daysAgo(int days, [int hour = 8]) =>
    DateTime(_today.year, _today.month, _today.day - days, hour);

class _Harness {
  _Harness(
    VehicleType type, {
    double? battery = 60,
    int? tariff,
    VehicleStatus status = VehicleStatus.active,
  }) : settings = FakeUserSettings(homeTariff: tariff),
       vehicles = FakeVehicleRepository(
         initial: [
           testVehicle(
             id: 'v1',
             vehicleType: type,
             powertrain: type.needsPowertrain
                 ? Powertrain.electricPetrol
                 : null,
             batteryCapacityKwh: type.hasBatteryCapacity ? battery : null,
             status: status,
             createdAt: DateTime(2025),
           ),
         ],
       );

  final auth = FakeAuthRepository(initialUser: const AuthUser(uid: 'u1'));
  final FakeVehicleRepository vehicles;
  final FakeUserSettings settings;
  final fuel = FakeFuelRepository();
  final charging = FakeChargingRepository();
  final expenses = FakeExpenseRepository();
  late AppLocalizations l10n;

  List<ChargingRecord> get charges => charging.records('u1', 'v1');

  void charge(
    String id,
    DateTime at,
    int odometer, {
    int before = 30,
    int after = 80,
    int amount = 2500,
    int? tariff,
    ChargingLocation location = ChargingLocation.home,
  }) => charging.seed(
    'u1',
    ChargingRecord(
      id: id,
      vehicleId: 'v1',
      details: ChargingDetails(
        chargedAt: at,
        energyKwh: 40,
        location: location,
        amountAgorot: amount,
        tariffPerKwh: tariff,
        odometerKm: odometer,
        batteryBefore: before,
        batteryAfter: after,
      ),
    ),
  );

  void refuel(String id, DateTime date, int odometer, {int amount = 20000}) =>
      fuel.seed(
        'u1',
        FuelRecord(
          id: id,
          vehicleId: 'v1',
          details: FuelDetails(
            refueledAt: CalendarDate.dateOnly(date),
            liters: 30,
            amountAgorot: amount,
            odometerKm: odometer,
          ),
        ),
      );

  Future<void> start(WidgetTester tester) async {
    addTearDown(auth.dispose);
    addTearDown(vehicles.dispose);
    l10n = await l10nFor(const Locale('en'));
    await pumpCarCareApp(
      tester,
      repository: auth,
      locale: const Locale('en'),
      size: PhoneSizes.large,
      garageServices: fakeGarageServices(
        vehicles: vehicles,
        fuel: fuel,
        charging: charging,
        settings: settings,
        expenses: expenses,
      ),
    );
  }
}

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(_key(key));
  await tester.pumpAndSettle();
  await tester.tap(_key(key));
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String key, String text) async {
  await tester.ensureVisible(_key(key));
  await tester.enterText(_key(key), text);
  await tester.pump();
}

Future<void> _choose(WidgetTester tester, String key, String item) async {
  await _tap(tester, key);
  await tester.tap(find.text(item).last);
  await tester.pumpAndSettle();
}

/// Fills the open form, except the cost.
Future<void> _fill(
  WidgetTester tester, {
  required String location,
  String energy = '40',
  String odometer = '10200',
  String before = '30',
  String after = '80',
}) async {
  await _enter(tester, 'chargingForm.energy', energy);
  await _choose(tester, 'chargingForm.location', location);
  await _enter(tester, 'chargingForm.odometer', odometer);
  await _enter(tester, 'chargingForm.batteryBefore', before);
  await _enter(tester, 'chargingForm.batteryAfter', after);
}

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(_key(key)).data!;

void main() {
  test('in Hebrew the number comes before its unit, and an amount has one '
      'space after it', () async {
    final he = await l10nFor(const Locale('he'));
    // First-strong isolate: the Hebrew unit makes the value right-to-left.
    expect(isolated(he.formatKwhPer100Km(15)), startsWith('\u206815.0 '));
    expect(he.formatCostPer100Km(4000), isNot(contains('\u00A0')));
    expect(he.formatTariff(6402), isNot(contains('\u00A0')));
    expect(he.formatTariff(6402), contains('0.6402'));
  });

  testWidgets('AC-11: each type offers only the actions that fit it', (
    tester,
  ) async {
    for (final type in VehicleType.values) {
      final h = _Harness(type);
      await h.start(tester);
      expect(
        _key('dashboard.addFuel'),
        type.canRefuel ? findsOneWidget : findsNothing,
        reason: type.name,
      );
      expect(
        _key('dashboard.addCharging'),
        type.canCharge ? findsOneWidget : findsNothing,
        reason: type.name,
      );
      await openFromNav(tester, 'myCar.fuel');
      expect(
        _key('fuel.add'),
        type.canRefuel ? findsOneWidget : findsNothing,
        reason: type.name,
      );
      expect(
        _key('charging.add'),
        type == VehicleType.electric ? findsOneWidget : findsNothing,
        reason: type.name,
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('AC-12: a home charge is priced with the tariff and gives '
      'kWh/100 km', (tester) async {
    final h = _Harness(VehicleType.electric, tariff: 6402)
      ..charge('c1', _daysAgo(3), 10000);
    await h.start(tester);
    expect(_text(tester, 'dashboard.electricValue'), h.l10n.fuelNotEnoughData);
    await openFromNav(tester, 'dashboard.addCharging');
    await _fill(tester, location: h.l10n.chargingLocationHome);
    expect(_text(tester, 'chargingForm.homeCostValue'), contains('25.61'));
    expect(_key('chargingForm.amount'), findsNothing);
    await _tap(tester, 'chargingForm.save');

    final saved = h.charges.firstWhere((r) => r.id != 'c1').details;
    expect(saved.amountAgorot, 2561);
    expect(saved.tariffPerKwh, 6402);
    expect(saved.date, _today);
    expect(saved.odometerDecreaseConfirmed, isFalse);
    expect(_text(tester, 'dashboard.electricValue'), contains('15.0'));

    await openFromNav(tester, 'myCar.fuel');
    expect(find.text(h.l10n.chargingLogTitle), findsOneWidget);
    expect(_text(tester, 'charging.latestValue'), contains('15.0'));
    expect(_key('fuel.trendNotEnough'), findsOneWidget);
  });

  testWidgets('FR-13: invalid values are rejected beside their fields', (
    tester,
  ) async {
    final h = _Harness(VehicleType.electric, tariff: 6402);
    await h.start(tester);
    await openFromNav(tester, 'dashboard.addCharging');
    await _tap(tester, 'chargingForm.save');
    for (final text in [
      h.l10n.chargingEnergyRequired,
      h.l10n.chargingLocationRequired,
      h.l10n.fuelOdometerRequired,
    ]) {
      expect(find.text(text), findsOneWidget);
    }
    expect(find.text(h.l10n.chargingBatteryRequired), findsNWidgets(2));

    await _fill(
      tester,
      location: h.l10n.chargingLocationHome,
      energy: '0',
      before: '80',
      after: '80',
    );
    await _tap(tester, 'chargingForm.save');
    expect(find.text(h.l10n.chargingEnergyNotPositive), findsOneWidget);
    expect(find.text(h.l10n.chargingBatteryNotHigher), findsOneWidget);
    await _enter(tester, 'chargingForm.batteryAfter', '101');
    await _tap(tester, 'chargingForm.save');
    expect(find.text(h.l10n.chargingBatteryInvalid), findsOneWidget);
    expect(h.charging.table.saveCalls, 0);
  });

  testWidgets('AC-14: without a tariff, saving asks to set one or enter the '
      'amount; setting it prices the charge', (tester) async {
    final h = _Harness(VehicleType.electric);
    await h.start(tester);
    await openFromNav(tester, 'dashboard.addCharging');
    await _fill(tester, location: h.l10n.chargingLocationHome);
    await _tap(tester, 'chargingForm.save');
    expect(_key('chargingForm.tariffError'), findsOneWidget);
    expect(h.charging.table.saveCalls, 0);

    await _tap(tester, 'chargingForm.setTariff');
    await _enter(tester, 'homeTariff.price', '0');
    await _tap(tester, 'homeTariff.save');
    expect(find.text(h.l10n.homeTariffNotPositive), findsOneWidget);
    await _enter(tester, 'homeTariff.price', '0.5');
    // A failed save stays in the dialog.
    h.settings.saveFailure = DataFailure.network;
    await _tap(tester, 'homeTariff.save');
    expect(_key('homeTariff.error'), findsOneWidget);
    h.settings.saveFailure = null;
    await _tap(tester, 'homeTariff.save');
    expect(_key('homeTariff.dialog'), findsNothing);
    expect(h.settings.homeTariff, 5000);

    expect(_text(tester, 'chargingForm.homeCostValue'), contains('20.00'));
    await _tap(tester, 'chargingForm.save');
    expect(h.charges.single.details.amountAgorot, 2000);
  });

  testWidgets('AC-14: without a tariff the amount can be entered instead', (
    tester,
  ) async {
    final h = _Harness(VehicleType.electric);
    await h.start(tester);
    await openFromNav(tester, 'dashboard.addCharging');
    await _fill(tester, location: h.l10n.chargingLocationHome);
    await _tap(tester, 'chargingForm.enterAmount');
    await _enter(tester, 'chargingForm.amount', '31.5');
    await _tap(tester, 'chargingForm.save');
    final saved = h.charges.single.details;
    expect(saved.amountAgorot, 3150);
    expect(saved.tariffPerKwh, isNull);
    expect(h.settings.saveCalls, 0);
  });

  testWidgets('a tariff that cannot be loaded is not shown as "not set"', (
    tester,
  ) async {
    final h = _Harness(VehicleType.electric, tariff: 6000)
      ..settings.fetchFailure = DataFailure.network;
    await h.start(tester);
    await openFromNav(tester, 'dashboard.addCharging');
    await _fill(tester, location: h.l10n.chargingLocationHome);
    expect(_key('chargingForm.tariffFailed'), findsOneWidget);
    expect(_key('chargingForm.setTariff'), findsNothing);
    h.settings.fetchFailure = null;
    await _tap(tester, 'chargingForm.retryTariff');
    expect(_text(tester, 'chargingForm.homeCostValue'), contains('24.00'));
  });

  testWidgets('AC-15, AC-20: free public charging counts once, as Charging, '
      'and the month is not "No data"', (tester) async {
    final h = _Harness(VehicleType.electric, tariff: 6402);
    await h.start(tester);
    await openFromNav(tester, 'dashboard.addCharging');
    await _fill(tester, location: h.l10n.chargingLocationPublic);
    await _enter(tester, 'chargingForm.amount', '-1');
    await _tap(tester, 'chargingForm.save');
    expect(find.text(h.l10n.chargingAmountNegative), findsOneWidget);
    await _enter(tester, 'chargingForm.amount', '0');
    await _tap(tester, 'chargingForm.save');
    final saved = h.charges.single;
    expect(saved.details.amountAgorot, 0);
    expect(saved.details.tariffPerKwh, isNull);
    expect(_key('expenses.noData'), findsNothing);
    expect(h.expenses.expenses('u1', 'v1'), isEmpty, reason: 'never copied');

    h.charge('paid', _today, 10100, amount: 4500);
    await tester.pumpAndSettle();
    final total = find.descendant(
      of: _key('dashboard.monthExpenses'),
      matching: _key('expenses.total'),
    );
    expect(tester.widget<Text>(total).data, contains('45.00'));

    await openFromNav(tester, 'myCar.expenses');
    expect(_key('expenses.category.charging'), findsOneWidget);
    final entry = _key('expenses.entry.charging/paid');
    await tester.scrollUntilVisible(
      entry,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(entry, findsOneWidget);
    await _tap(tester, 'expenses.entry.charging/paid');
    expect(_key('charging.record.paid'), findsOneWidget);
  });

  testWidgets('EXP-AC-05: the expense form offers Charging, with the note '
      'against counting twice', (tester) async {
    final h = _Harness(VehicleType.petrol);
    await h.start(tester);
    await openFromNav(tester, 'add.expense');
    await _tap(tester, 'expenseForm.category');
    expect(
      find.byType(DropdownMenuItem<ExpenseCategory>).evaluate().length,
      greaterThanOrEqualTo(7),
    );
    await tester.tap(find.text(h.l10n.expenseCategoryCharging).last);
    await tester.pumpAndSettle();
    expect(find.text(h.l10n.expenseAutoChargingNote), findsOneWidget);
  });

  testWidgets('AC-16: a missing battery capacity is asked for and opens the '
      'vehicle form', (tester) async {
    final h = _Harness(VehicleType.electric, battery: null)
      ..charge('c1', _daysAgo(3), 10000)
      ..charge('c2', _daysAgo(1), 10200);
    await h.start(tester);
    expect(
      _text(tester, 'dashboard.electricValue'),
      h.l10n.electricNoCapacityTitle,
    );
    await openFromNav(tester, 'myCar.fuel');
    expect(_key('charging.noCapacity'), findsOneWidget);
    await _tap(tester, 'charging.addCapacity');
    await _enter(tester, 'vehicleForm.battery', '60');
    await _tap(tester, 'vehicleForm.save');
    expect(_text(tester, 'charging.latestValue'), contains('15.0'));
  });

  testWidgets(
    'FR-14: a lower odometer than at the previous charge is corrected '
    'or confirmed',
    (tester) async {
      final h = _Harness(VehicleType.electric, tariff: 6402)
        ..charge('c1', _daysAgo(1), 10000);
      await h.start(tester);
      await openFromNav(tester, 'dashboard.addCharging');
      await _fill(
        tester,
        location: h.l10n.chargingLocationHome,
        odometer: '9000',
      );
      await _tap(tester, 'chargingForm.save');
      expect(find.text(h.l10n.energyDecreaseTitle), findsOneWidget);
      await _tap(tester, 'fuel.decreaseCorrect');
      expect(h.charges, hasLength(1));
      await _tap(tester, 'chargingForm.save');
      await _tap(tester, 'fuel.decreaseConfirm');
      expect(
        h.charges
            .firstWhere((r) => r.id != 'c1')
            .details
            .odometerDecreaseConfirmed,
        isTrue,
      );
    },
  );

  testWidgets('AC-19: a plug-in hybrid has two tabs and one estimated cost, '
      'never separate consumption', (tester) async {
    final h = _Harness(VehicleType.plugInHybrid)
      ..refuel('f1', _daysAgo(9), 10000, amount: 25000)
      ..charge('c1', _daysAgo(5), 10150, amount: 2000)
      ..refuel('f2', _daysAgo(1), 10500, amount: 18000);
    await h.start(tester);
    expect(_text(tester, 'dashboard.energyCostValue'), contains('40.00'));
    expect(_key('dashboard.fuel'), findsNothing);
    expect(_key('dashboard.electric'), findsNothing);
    await openFromNav(tester, 'myCar.fuel');
    expect(_text(tester, 'energy.costValue'), contains('40.00'));
    expect(find.text(h.l10n.energyCostEstimate), findsOneWidget);
    expect(_key('fuel.consumption'), findsNothing);
    expect(_key('charging.consumption'), findsNothing);
    expect(_key('fuel.trend'), findsNothing);

    expect(_key('fuel.record.f2'), findsOneWidget);
    expect(_key('charging.record.c1'), findsNothing);
    await _tap(tester, 'fuel.tab.charging');
    expect(_key('charging.record.c1'), findsOneWidget);
    expect(_key('fuel.record.f2'), findsNothing);
    expect(_key('charging.add'), findsOneWidget);
    expect(_key('fuel.add'), findsNothing);
  });

  testWidgets('a plug-in hybrid refuel is checked against its charges too', (
    tester,
  ) async {
    final h = _Harness(VehicleType.plugInHybrid)
      ..charge('c1', _daysAgo(2), 10500);
    await h.start(tester);
    await openFromNav(tester, 'dashboard.addFuel');
    expect(find.text(h.l10n.fuelFullTankHintPlugIn), findsOneWidget);
    await _enter(tester, 'fuelForm.liters', '30');
    await _enter(tester, 'fuelForm.amount', '200');
    await _enter(tester, 'fuelForm.odometer', '10400');
    await _tap(tester, 'fuelForm.save');
    expect(find.textContaining('previous charging'), findsOneWidget);
    expect(find.textContaining('cost per 100 km'), findsWidgets);
    expect(h.fuel.records('u1', 'v1'), isEmpty);
  });

  testWidgets('AC-21: a new tariff leaves saved costs; editing keeps the '
      'tariff of the charge', (tester) async {
    final h = _Harness(VehicleType.electric, tariff: 9000)
      ..charge('c1', _daysAgo(1), 10000, amount: 2000, tariff: 5000);
    await h.start(tester);
    await openFromNav(tester, 'myCar.fuel');
    await _tap(tester, 'charging.record.c1');
    expect(_text(tester, 'chargingForm.homeCostValue'), contains('20.00'));
    expect(find.text(h.l10n.chargingRecordTariffNote), findsOneWidget);
    await _enter(tester, 'chargingForm.energy', '50');
    await _tap(tester, 'chargingForm.save');
    final d = h.charges.single.details;
    expect((d.amountAgorot, d.tariffPerKwh), (2500, 5000));
    expect(d.chargedAt, _daysAgo(1));
  });

  testWidgets('FR-10: a failed save keeps the values; a retry saves once', (
    tester,
  ) async {
    final h = _Harness(VehicleType.electric, tariff: 6402)
      ..charging.table.saveFailure = DataFailure.network;
    await h.start(tester);
    await openFromNav(tester, 'dashboard.addCharging');
    await _fill(tester, location: h.l10n.chargingLocationHome);
    await _tap(tester, 'chargingForm.save');
    expect(_key('chargingForm.error'), findsOneWidget);
    expect(h.charges, isEmpty);
    h.charging.table.saveFailure = null;
    await _tap(tester, 'chargingForm.save');
    expect(h.charges, hasLength(1));
    expect(h.charges.single.details.energyKwh, 40);
  });

  testWidgets('a charge is deleted only after confirming', (tester) async {
    final h = _Harness(VehicleType.electric)..charge('c1', _daysAgo(1), 10000);
    await h.start(tester);
    await openFromNav(tester, 'myCar.fuel');
    await _tap(tester, 'charging.record.c1');
    await _tap(tester, 'chargingForm.delete');
    await _tap(tester, 'confirm.cancel');
    expect(h.charges, hasLength(1));
    await _tap(tester, 'chargingForm.delete');
    await _tap(tester, 'confirm.ok');
    expect(h.charges, isEmpty);
    expect(_key('charging.empty'), findsOneWidget);
  });

  testWidgets('AC-15: after a change to petrol, old charges stay listed and '
      'editable, their costs count, and no new ones are offered', (
    tester,
  ) async {
    final h = _Harness(VehicleType.petrol)..charge('c1', _today, 10000);
    await h.start(tester);
    expect(
      find.descendant(
        of: _key('dashboard.monthExpenses'),
        matching: _key('expenses.category.charging'),
      ),
      findsOneWidget,
    );
    await openFromNav(tester, 'myCar.fuel');
    expect(_key('charging.record.c1'), findsOneWidget);
    expect(_key('charging.add'), findsNothing);
    await _tap(tester, 'charging.record.c1');
    await _enter(tester, 'chargingForm.odometer', '10050');
    await _tap(tester, 'chargingForm.save');
    expect(h.charges.single.details.odometerKm, 10050);
  });

  testWidgets('an archived vehicle shows its charges read-only', (
    tester,
  ) async {
    final h = _Harness(VehicleType.electric, status: VehicleStatus.archived)
      ..charge('c1', _daysAgo(3), 10000);
    await h.start(tester);
    await openFromNav(tester, 'garage');
    await _tap(tester, 'garage.tabArchived');
    await _tap(tester, 'garage.vehicle.v1');
    await _tap(tester, 'vehicleDetails.fuel');
    expect(_key('charging.record.c1'), findsOneWidget);
    expect(_key('charging.add'), findsNothing);
    await _tap(tester, 'charging.record.c1');
    expect(_key('chargingForm.save'), findsNothing);
  });
}
