// Charging: calculations, validation, chronological order and mapping.
// Traceability: FUEL-FR-03/14 (lower odometer), FUEL-FR-07 (trend),
// FUEL-FR-13 (invalid values), FUEL-FR-15/16 (cost), FUEL-FR-17/18
// (electricity consumption), FUEL-FR-19 (plug-in hybrid cost),
// FUEL-AC-12, 15, 16, 19, 21, FUEL-NFR-01/02.
import 'package:car_care/features/fuel/data/firestore_charging_repository.dart';
import 'package:car_care/features/fuel/domain/charging_record.dart';
import 'package:car_care/features/fuel/domain/charging_validators.dart';
import 'package:car_care/features/fuel/domain/electric_consumption.dart';
import 'package:car_care/features/fuel/domain/energy_cost.dart';
import 'package:car_care/features/fuel/domain/fuel_record.dart';
import 'package:car_care/features/fuel/domain/home_tariff.dart';
import 'package:car_care/features/fuel/domain/odometer_history.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:flutter_test/flutter_test.dart';

ChargingRecord charge(
  String id,
  DateTime at,
  int odometer, {
  int before = 30,
  int after = 80,
  double kwh = 40,
  int amount = 2500,
  int? tariff,
  ChargingLocation location = ChargingLocation.home,
  bool confirmedDecrease = false,
}) => ChargingRecord(
  id: id,
  vehicleId: 'v1',
  details: ChargingDetails(
    chargedAt: at,
    energyKwh: kwh,
    location: location,
    amountAgorot: amount,
    tariffPerKwh: tariff,
    odometerKm: odometer,
    batteryBefore: before,
    batteryAfter: after,
    odometerDecreaseConfirmed: confirmedDecrease,
  ),
);

FuelRecord refuel(
  String id,
  int day,
  int odometer, {
  int hour = 8,
  int minute = 0,
  int amount = 20000,
  bool confirmedDecrease = false,
}) => FuelRecord(
  id: id,
  vehicleId: 'v1',
  details: FuelDetails(
    refueledAt: DateTime(2026, 11, day, hour, minute),
    liters: 30,
    amountAgorot: amount,
    odometerKm: odometer,
    odometerDecreaseConfirmed: confirmedDecrease,
  ),
);

DateTime nov(int day, [int hour = 8, int minute = 0]) =>
    DateTime(2026, 11, day, hour, minute);

ElectricConsumption consumption(
  List<ChargingRecord> records, {
  double? capacity = 60,
}) => ElectricConsumption.of(records, batteryCapacityKwh: capacity);

void main() {
  test('FUEL-FR-11: which types refuel, charge and get which figure', () {
    expect(VehicleType.values.where((t) => t.canCharge), [
      VehicleType.plugInHybrid,
      VehicleType.electric,
    ]);
    for (final t in VehicleType.values) {
      expect(
        [
          t.showsFuelConsumption,
          t.showsElectricConsumption,
          t.showsEnergyCost,
        ].where((shown) => shown),
        hasLength(1),
        reason: '${t.name} has exactly one figure',
      );
    }
  });

  group('HomeTariff (FUEL-FR-15)', () {
    test('cost is energy x tariff, rounded half up to the agora', () {
      int cost(int energy, int tariff) =>
          HomeTariff.costAgorot(energyHundredths: energy, tariff: tariff);
      expect(cost(4000, 6402), 2561); // 40 kWh x 0.6402 = 25.608
      expect(cost(4000, 6000), 2400);
      expect(cost(100, 50), 1); // 0.005 rounds up
      expect(cost(100, 49), 0);
      expect(cost(100000, 100000), 1000000); // both maximums
    });

    test('parses up to four decimals and shows them back', () {
      expect(HomeTariff.parse('0.6402').value, 6402);
      expect(HomeTariff.parse('0,64').value, 6400);
      expect(HomeTariff.toInputText(6402), '0.6402');
      expect(HomeTariff.toInputText(6400), '0.64');
      expect(ChargingValidators.tariff('10'), isNull);
      for (final (text, error) in [
        ('', TariffFieldError.required),
        ('abc', TariffFieldError.invalid),
        ('0.64021', TariffFieldError.tooManyDecimals),
        ('0', TariffFieldError.notPositive),
        ('-1', TariffFieldError.notPositive),
        ('10.0001', TariffFieldError.tooLarge),
      ]) {
        expect(ChargingValidators.tariff(text), error, reason: text);
      }
    });
  });

  group('ElectricConsumption (FUEL-FR-17/18)', () {
    test('AC-12: 60 kWh, 80% to 30% over 200 km is 15 kWh/100 km', () {
      final c = consumption([
        charge('b', nov(5), 10200, before: 30),
        charge('a', nov(1), 10000, after: 80),
      ]);
      final r = c.latest!;
      expect(r.kwhPer100Km, closeTo(15, 1e-9));
      expect(r.usedKwh, closeTo(30, 1e-9));
      expect((r.fromRecordId, r.toRecordId, r.distanceKm), ('a', 'b', 200));
      expect(c.resultFor('b'), same(r));
      expect(c.resultFor('a'), isNull);
      expect(c.trend, isNull, reason: 'a single result has no trend');
    });

    test('AC-16: no result for a first charge or without a capacity', () {
      expect(consumption(const []).latest, isNull);
      expect(consumption([charge('a', nov(1), 10000)]).latest, isNull);
      final two = [charge('a', nov(1), 10000), charge('b', nov(5), 10200)];
      expect(consumption(two, capacity: null).latest, isNull);
      expect(consumption(two, capacity: 0).latest, isNull);
      expect(consumption(two, capacity: null).averageKwhPer100Km, isNull);
    });

    test('no result without a positive distance or battery drop', () {
      expect(
        consumption([charge('a', nov(1), 10000), charge('b', nov(5), 10000)])
            .latest,
        isNull,
      );
      for (final before in [80, 90]) {
        expect(
          consumption([
            charge('a', nov(1), 10000, after: 80),
            charge('b', nov(5), 10200, before: before, after: 95),
          ]).latest,
          isNull,
          reason: 'battery at $before% before, 80% after the previous charge',
        );
      }
    });

    test('a charge whose odometer went down is used on neither side', () {
      final records = [
        charge('a', nov(1), 10000),
        charge('b', nov(2), 9000, confirmedDecrease: true),
        charge('c', nov(3), 9200),
        charge('d', nov(4), 9400),
      ];
      expect(consumption(records).results.map((r) => r.toRecordId), ['d']);
      expect(ElectricConsumption.decreasedRecordIds(records), {'b'});
      // Lower but not flagged (an earlier record was corrected later).
      expect(
        ElectricConsumption.decreasedRecordIds([
          records[0],
          charge('b', nov(2), 9000),
        ]),
        {'b'},
      );
    });

    test('FUEL-FR-07: the trend averages energy over distance', () {
      final t = consumption([
        charge('a', nov(1), 10000, after: 80),
        charge('b', nov(5), 10200, before: 30, after: 90), // 30 kWh: 15
        charge('c', nov(9), 10500, before: 30), // 36 kWh / 300 km: 12
      ]).trend!;
      expect(t.averageKwhPer100Km, closeTo(66 / 500 * 100, 1e-9));
      expect(t.changePercent, closeTo(-20, 1e-9));
    });

    test('several charges on one day are ordered by their time', () {
      final morning = charge('m', nov(5, 7, 30), 10100, before: 50, after: 90);
      final evening = charge('e', nov(5, 19), 10300, before: 40, after: 80);
      final before = charge('a', nov(1), 10000, after: 80);
      for (final order in [
        [before, morning, evening],
        [evening, before, morning],
      ]) {
        expect(consumption(order).results.map((r) => r.toRecordId), ['m', 'e']);
      }
      // The time decides, also when the odometer says otherwise.
      expect(
        ElectricConsumption.decreasedRecordIds([
          charge('late', nov(5, 19), 10000),
          charge('early', nov(5, 7), 10200),
        ]),
        {'late'},
      );
    });
  });

  group('EnergyCost of a plug-in hybrid (FUEL-FR-19, AC-19)', () {
    test('costs after the first record over the whole distance', () {
      final c = EnergyCost.of(
        [refuel('f1', 1, 10000, amount: 25000), refuel('f2', 9, 10500)],
        [charge('c1', nov(5), 10150, amount: 0)],
      )!;
      expect(c.costAgorot, 20000);
      expect(c.distanceKm, 500);
      expect(c.agorotPer100Km, 4000);
      expect(c.recordCount, 3);
      expect((c.from, c.to), (DateTime(2026, 11, 1), DateTime(2026, 11, 9)));
    });

    test('not enough data: one record, or no distance', () {
      expect(EnergyCost.of(const [], const []), isNull);
      expect(EnergyCost.of([refuel('f1', 1, 10000)], const []), isNull);
      expect(
        EnergyCost.of([refuel('f1', 1, 10000)], [charge('c1', nov(2), 10000)]),
        isNull,
      );
    });

    test('a confirmed lower odometer starts a new range; only the latest '
        'range counts', () {
      final refuels = [
        refuel('f1', 1, 50000),
        refuel('f2', 5, 50400),
        refuel('f3', 7, 1000, confirmedDecrease: true),
      ];
      expect(EnergyCost.of(refuels, const []), isNull);
      final c = EnergyCost.of(refuels, [
        charge('c1', nov(9), 1200, amount: 3000),
      ])!;
      expect(c.agorotPer100Km, 1500);
      expect(c.from, DateTime(2026, 11, 7));
      expect(EnergyCost.rangeStartKeys(refuels, const []), {'fuel/f3'});
    });
  });

  group('OdometerHistory (FUEL-FR-03/14)', () {
    final refuels = [refuel('f1', 1, 10000), refuel('f2', 5, 10300, hour: 12)];
    final charges = [
      charge('c1', nov(3), 10200),
      charge('c2', nov(5, 7), 10250),
      charge('c3', nov(5, 20), 10400),
    ];

    test('merges by date and time, refuels and charges together', () {
      expect(OdometerHistory.merge(refuels, charges).map((e) => e.id), [
        'f1',
        'c1',
        'c2',
        'f2',
        'c3',
      ]);
    });

    test('several refuels on one day are ordered by their time', () {
      final day = [
        refuel('late', 5, 100, hour: 18),
        refuel('early', 5, 300, hour: 6),
        refuel('noon', 5, 200, hour: 12),
      ];
      expect(OdometerHistory.merge(day, const []).map((e) => e.id), [
        'early',
        'noon',
        'late',
      ], reason: 'by time, not by odometer');
      final sorted = [...day]..sort(FuelRecord.chronological);
      expect(sorted.map((r) => r.id), ['early', 'noon', 'late']);
    });

    test('in the same minute: by odometer, a refuel before a charge with the '
        'same one', () {
      expect(
        OdometerHistory.merge(
          [refuel('f', 5, 200, hour: 9), refuel('g', 5, 100, hour: 9)],
          [charge('c', nov(5, 9), 200)],
        ).map((e) => e.id),
        ['g', 'f', 'c'],
      );
    });

    test('the merged order does not depend on the input order, also with a '
        'decrease on the same day', () {
      final day = [
        charge('x', nov(5, 10), 200),
        charge('y', nov(5, 12), 100, confirmedDecrease: true),
      ];
      for (final c in [day, day.reversed.toList()]) {
        expect(
          OdometerHistory.merge([refuel('z', 5, 150)], c).map((e) => e.id),
          ['z', 'x', 'y'],
        );
      }
    });

    test('a charge is compared with the latest refuel or charge before it, '
        'earlier the same day too', () {
      OdometerEntry? at(DateTime time, int km) =>
          OdometerHistory.decreaseAtCharge(
            refuels,
            charges,
            chargedAt: time,
            odometerKm: km,
          );
      expect(at(nov(4), 10199)!.id, 'c1');
      expect(at(nov(4), 10199)!.isCharge, isTrue);
      expect(at(nov(2), 9999)!.isCharge, isFalse);
      expect(at(nov(4), 10200), isNull);
      expect(at(nov(5, 12), 10249)!.id, 'c2');
      expect(at(nov(5, 6), 10249), isNull, reason: 'before c2');
      expect(at(nov(5, 13), 10299)!.id, 'f2', reason: 'refuel at 12:00');
      expect(at(DateTime(2026, 10, 1), 1), isNull, reason: 'nothing before');
    });

    test('a refuel is compared with the latest refuel or charge before it, '
        'earlier the same day too', () {
      OdometerEntry? at(DateTime time, int km) =>
          OdometerHistory.decreaseAtRefuel(
            refuels,
            charges,
            refueledAt: time,
            odometerKm: km,
          );
      expect(at(nov(4), 10100)!.id, 'c1');
      expect(at(nov(6), 10399)!.id, 'c3');
      expect(at(nov(6), 10400), isNull);
      // Same day: only the records before the refuel's time count.
      expect(at(nov(5, 8), 10210)!.id, 'c2', reason: 'after c2 at 07:00');
      expect(at(nov(5, 6), 10210), isNull, reason: 'before c2');
      expect(at(nov(5, 21), 10399)!.id, 'c3');
      expect(at(nov(5, 13), 10299)!.id, 'f2', reason: 'refuel at 12:00');
      // A record in the same minute has no known order.
      expect(at(nov(5, 12), 10299), isNull, reason: 'f2 is at 12:00 too');
      expect(at(nov(1), 5), isNull);
    });
  });

  group('ChargingValidators (FUEL-FR-12/13/16)', () {
    test('energy, amount and battery level', () {
      for (final (text, error) in [
        ('40.5', null),
        ('1000', null),
        ('', ChargingFieldError.energyRequired),
        ('x', ChargingFieldError.energyInvalid),
        ('0', ChargingFieldError.energyNotPositive),
        ('-3', ChargingFieldError.energyNotPositive),
        ('40.555', ChargingFieldError.energyTooManyDecimals),
        ('1000.01', ChargingFieldError.energyTooLarge),
      ]) {
        expect(ChargingValidators.energy(text), error, reason: text);
      }
      for (final (text, error) in [
        ('0', null), // AC-15: free charging
        ('25.60', null),
        ('', ChargingFieldError.amountRequired),
        ('-1', ChargingFieldError.amountNegative),
        ('1.234', ChargingFieldError.amountTooManyDecimals),
        ('1000001', ChargingFieldError.amountTooLarge),
      ]) {
        expect(ChargingValidators.amount(text), error, reason: text);
      }
      for (final (before, after, error) in [
        ('0', '100', null),
        ('30', '31', null),
        ('30', '30', ChargingFieldError.batteryNotHigher),
        ('30', '20', ChargingFieldError.batteryNotHigher),
        ('30', '101', ChargingFieldError.batteryInvalid),
        ('30', '', ChargingFieldError.batteryRequired),
        ('', '50', null), // the missing "before" is reported there
      ]) {
        expect(
          ChargingValidators.batteryAfter(after, before: before),
          error,
          reason: '$before to $after',
        );
      }
      for (final text in ['101', '-1', '5.5']) {
        expect(
          ChargingValidators.batteryBefore(text),
          ChargingFieldError.batteryInvalid,
        );
      }
      expect(
        ChargingValidators.location(null),
        ChargingFieldError.locationRequired,
      );
      expect(
        ChargingValidators.odometer(''),
        ChargingFieldError.odometerRequired,
      );
      expect(
        ChargingValidators.odometer('2000001'),
        ChargingFieldError.odometerTooLarge,
      );
    });

    test('not in the future: the date by day, the time by the minute', () {
      final now = DateTime(2026, 11, 5, 14, 30);
      expect(ChargingValidators.date(null), ChargingFieldError.dateRequired);
      expect(
        ChargingValidators.date(nov(6), now: now),
        ChargingFieldError.dateInFuture,
      );
      expect(ChargingValidators.time(nov(5, 14, 30), now: now), isNull);
      expect(
        ChargingValidators.time(nov(5, 14, 31), now: now),
        ChargingFieldError.timeInFuture,
      );
      expect(ChargingValidators.time(nov(4, 23), now: now), isNull);
      // A later day is one error, under the date.
      expect(ChargingValidators.time(nov(6), now: now), isNull);
    });

    test('buildDetails: a tariff calculates the cost, otherwise it is the '
        'entered amount', () {
      ChargingDetails build({int? tariff, String amount = ''}) =>
          ChargingValidators.buildDetails(
            chargedAt: nov(5, 21, 15),
            energy: '40',
            location: ChargingLocation.home,
            amount: amount,
            tariff: tariff,
            odometer: '10000',
            batteryBefore: '20',
            batteryAfter: '80',
          );
      final home = build(tariff: 6402);
      expect(home.amountAgorot, 2561);
      expect(home.tariffPerKwh, 6402);
      expect(home.date, DateTime(2026, 11, 5));
      final free = build(amount: '0');
      expect(free.amountAgorot, 0);
      expect(free.tariffPerKwh, isNull);
    });
  });

  test('ChargingMapper: round trip with the local date and time', () {
    final r = charge(
      'c',
      nov(5, 0, 5),
      10000,
      tariff: 6402,
      amount: 2561,
      confirmedDecrease: true,
    );
    final map = {...ChargingMapper.toMap(r.details), 'vehicleId': 'v1'};
    expect(map['date'], '2026-11-05');
    expect(map['time'], '00:05');
    final back = ChargingMapper.fromMap('c', map)!;
    expect(back.details, r.details);
    expect(back.vehicleId, 'v1');
    for (final (field, value) in [
      ('date', '2026-02-31'),
      ('time', '24:00'),
      ('time', null),
      ('location', 'work'),
      ('energyKwh', null),
      ('batteryAfter', null),
    ]) {
      expect(
        ChargingMapper.fromMap('c', {...map, field: value}),
        isNull,
        reason: '$field: $value',
      );
    }
  });
}
