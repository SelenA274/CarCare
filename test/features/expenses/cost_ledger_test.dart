// Expenses: validation, the combined cost ledger and the monthly summary.
// Traceability: EXP-FR-01/03 (amount, date, category), EXP-FR-04 (date
// range), EXP-FR-05/06 (monthly total and categories, "No data"),
// EXP-FR-07 (fuel and maintenance costs included, never counted twice).
import 'package:car_care/features/expenses/data/firestore_expense_repository.dart';
import 'package:car_care/features/expenses/domain/cost_ledger.dart';
import 'package:car_care/features/expenses/domain/expense.dart';
import 'package:car_care/features/fuel/domain/charging_record.dart';
import 'package:car_care/features/fuel/domain/fuel_record.dart';
import 'package:car_care/features/maintenance/domain/maintenance_record.dart';
import 'package:car_care/shared/formatting/calendar_date.dart';
import 'package:flutter_test/flutter_test.dart';

Expense expense(
  String id,
  DateTime date,
  int amount, [
  ExpenseCategory category = ExpenseCategory.insurance,
]) => Expense(
  id: id,
  vehicleId: 'v1',
  details: ExpenseDetails(amountAgorot: amount, date: date, category: category),
);

FuelRecord fuel(String id, DateTime date, int amount) => FuelRecord(
  id: id,
  vehicleId: 'v1',
  details: FuelDetails(
    refueledAt: date,
    liters: 40,
    amountAgorot: amount,
    odometerKm: 10000,
  ),
);

MaintenanceRecord service(String id, DateTime date, int? cost) =>
    MaintenanceRecord(
      id: id,
      vehicleId: 'v1',
      details: MaintenanceDetails(
        type: MaintenanceEventType.repair,
        date: date,
        costAgorot: cost,
      ),
    );

void main() {
  group('ExpenseValidators', () {
    test('amount must be a positive sum with up to 2 decimals', () {
      expect(ExpenseValidators.amount(''), ExpenseFieldError.amountRequired);
      expect(
        ExpenseValidators.amount('0'),
        ExpenseFieldError.amountNotPositive,
      );
      expect(
        ExpenseValidators.amount('-20'),
        ExpenseFieldError.amountNotPositive,
      );
      expect(
        ExpenseValidators.amount('1,2,3'),
        ExpenseFieldError.amountInvalid,
      );
      expect(
        ExpenseValidators.amount('1.005'),
        ExpenseFieldError.amountTooManyDecimals,
      );
      expect(
        ExpenseValidators.amount('1000000.01'),
        ExpenseFieldError.amountTooLarge,
      );
      expect(ExpenseValidators.amount('450,50'), isNull);
    });

    test('date, category and vehicle are required', () {
      expect(ExpenseValidators.date(null), ExpenseFieldError.dateRequired);
      expect(
        ExpenseValidators.category(null),
        ExpenseFieldError.categoryRequired,
      );
      expect(
        ExpenseValidators.vehicle(null),
        ExpenseFieldError.vehicleRequired,
      );
    });

    test('exactly the seven categories of the PRD', () {
      expect(ExpenseCategory.values.map((c) => c.name), [
        'fuel',
        'charging',
        'maintenance',
        'insurance',
        'licensing',
        'tires',
        'other',
      ]);
    });

    test('buildDetails keeps exact agorot and drops an empty note', () {
      final d = ExpenseValidators.buildDetails(
        amount: '\u20AA1200.5',
        date: DateTime(2026, 11, 2, 9),
        category: ExpenseCategory.tires,
        note: '   ',
      );
      expect(d.amountAgorot, 120050);
      expect(d.date, DateTime(2026, 11, 2));
      expect(d.note, isNull);
    });
  });

  group('CostLedger', () {
    final nov = DateTime(2026, 11, 10);
    final dec = DateTime(2026, 12, 1);

    test('includes expenses, refuels and maintenance costs once each', () {
      final ledger = CostLedger.of(
        expenses: [
          expense('e1', nov, 100000),
          expense('e1', nov, 100000), // same record delivered twice
        ],
        fuel: [fuel('f1', nov, 28000)],
        charging: const [],
        maintenance: [
          service('m1', nov, 45000),
          service('m2', nov, null), // no cost: not an expense
          service('m3', nov, 0), // \u20AA0: not an expense
        ],
      );
      expect(
        ledger.entries.map((e) => e.key),
        unorderedEquals(['expense/e1', 'fuel/f1', 'maintenance/m1']),
      );
      final s = ledger.month(2026, 11);
      expect(s.totalAgorot, 173000);
      expect(s.entryCount, 3);
      expect(s.byCategory[ExpenseCategory.insurance], 100000);
      expect(s.byCategory[ExpenseCategory.fuel], 28000);
      expect(s.byCategory[ExpenseCategory.maintenance], 45000);
      expect(s.byCategory[ExpenseCategory.tires], 0);
      expect(s.byCategory.keys, ExpenseCategory.values);
    });

    test('EXP-AC-11, FUEL-AC-20: a charge is counted once, under Charging; '
        'free charging keeps the month from being empty', () {
      ChargingRecord charge(String id, int amount) => ChargingRecord(
        id: id,
        vehicleId: 'v1',
        details: ChargingDetails(
          chargedAt: DateTime(2026, 11, 30, 23, 59),
          energyKwh: 40,
          location: ChargingLocation.home,
          amountAgorot: amount,
          odometerKm: 1000,
          batteryBefore: 20,
          batteryAfter: 80,
        ),
      );
      CostLedger ledger(List<ChargingRecord> charges) => CostLedger.of(
        expenses: const [],
        fuel: const [],
        charging: charges,
        maintenance: const [],
      );
      // The same record delivered twice.
      final s = ledger([charge('c1', 2561), charge('c1', 2561)])
          .month(2026, 11);
      expect(s.entryCount, 1);
      expect(s.totalAgorot, 2561);
      expect(s.byCategory[ExpenseCategory.charging], 2561);
      expect(s.byCategory[ExpenseCategory.fuel], 0);

      final free = ledger([charge('c1', 0)]);
      expect(free.month(2026, 11).isEmpty, isFalse);
      expect(free.month(2026, 11).totalAgorot, 0);
      expect(free.month(2026, 12).isEmpty, isTrue);
    });

    test('an id shared across sources is not merged', () {
      final ledger = CostLedger.of(
        expenses: [expense('x', nov, 1)],
        fuel: [fuel('x', nov, 2)],
        charging: const [],
        maintenance: [service('x', nov, 3)],
      );
      expect(ledger.month(2026, 11).totalAgorot, 6);
    });

    test('months are separate; a month without costs is empty', () {
      final ledger = CostLedger.of(
        expenses: [expense('e1', nov, 100), expense('e2', dec, 200)],
        fuel: const [],
        charging: const [],
        maintenance: const [],
      );
      expect(ledger.month(2026, 11).totalAgorot, 100);
      expect(ledger.month(2026, 12).totalAgorot, 200);
      expect(ledger.month(2026, 10).isEmpty, isTrue);
      expect(ledger.month(2026, 10).totalAgorot, 0);
    });

    test('newest first and filtered by an inclusive date range', () {
      final ledger = CostLedger.of(
        expenses: [
          expense('e1', DateTime(2026, 11, 1), 1),
          expense('e2', DateTime(2026, 11, 30), 2),
          expense('e3', DateTime(2026, 12, 1), 3),
        ],
        fuel: const [],
        charging: const [],
        maintenance: const [],
      );
      expect(ledger.entries.map((e) => e.recordId), ['e3', 'e2', 'e1']);
      final inRange = ledger.inRange(
        CalendarRange(DateTime(2026, 11, 1), DateTime(2026, 11, 30)),
      );
      expect(inRange.map((e) => e.recordId), ['e2', 'e1']);
    });
  });

  test('ExpenseMapper round trip', () {
    final e = Expense(
      id: 'e1',
      vehicleId: 'v1',
      details: ExpenseDetails(
        amountAgorot: 4550,
        date: DateTime(2026, 2, 28),
        category: ExpenseCategory.licensing,
        note: 'Annual license',
      ),
    );
    final map = {...ExpenseMapper.toMap(e.details), 'vehicleId': 'v1'};
    expect(map['currency'], 'ILS');
    expect(map['category'], 'licensing');
    expect(ExpenseMapper.fromMap('e1', map)!.details, e.details);
    expect(
      ExpenseMapper.fromMap('e1', {...map, 'category': 'parking'}),
      isNull,
    );
  });
}
