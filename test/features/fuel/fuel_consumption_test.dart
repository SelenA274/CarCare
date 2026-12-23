// Fuel consumption (full-to-full) and refuel validation.
// Traceability: FUEL-FR-02 (positive values), FUEL-FR-04/05 (full-to-full, partial litres
// included), FUEL-FR-06 (not enough data), FUEL-FR-07 (trend with at least
// two results). A lower odometer (FUEL-FR-03) is in charging_domain_test.
import 'package:car_care/features/fuel/data/firestore_fuel_repository.dart';
import 'package:car_care/features/fuel/domain/fuel_consumption.dart';
import 'package:car_care/features/fuel/domain/fuel_record.dart';
import 'package:car_care/features/fuel/domain/fuel_validators.dart';
import 'package:flutter_test/flutter_test.dart';

FuelRecord refuel(
  String id,
  int day,
  int odometer,
  double liters, {
  bool full = true,
  bool confirmedDecrease = false,
  int amount = 30000,
}) => FuelRecord(
  id: id,
  vehicleId: 'v1',
  details: FuelDetails(
    refueledAt: DateTime(2026, 11, day),
    liters: liters,
    amountAgorot: amount,
    odometerKm: odometer,
    fullTank: full,
    odometerDecreaseConfirmed: confirmedDecrease,
  ),
);

void main() {
  group('FuelConsumption', () {
    test('no records or only the first full refuel: not enough data', () {
      expect(FuelConsumption.of(const []).latest, isNull);
      expect(FuelConsumption.of([refuel('a', 1, 10000, 40)]).latest, isNull);
      expect(FuelConsumption.of([refuel('a', 1, 10000, 40)]).trend, isNull);
    });

    test('two full refuels give distance / litres of the second', () {
      final c = FuelConsumption.of([
        refuel('b', 10, 10600, 40),
        refuel('a', 1, 10000, 45),
      ]);
      expect(c.results, hasLength(1));
      final r = c.latest!;
      expect(r.fromRecordId, 'a');
      expect(r.toRecordId, 'b');
      expect(r.distanceKm, 600);
      expect(r.liters, 40);
      expect(r.kmPerLiter, 15);
      expect(c.resultFor('b'), same(r));
      expect(c.resultFor('a'), isNull);
      expect(c.trend, isNull, reason: 'a single result has no trend');
    });

    test('partial refuels in between add their litres', () {
      final c = FuelConsumption.of([
        refuel('a', 1, 10000, 40),
        refuel('p', 5, 10300, 10, full: false),
        refuel('b', 10, 10700, 25),
      ]);
      expect(c.latest!.liters, 35);
      expect(c.latest!.distanceKm, 700);
      expect(c.latest!.kmPerLiter, 20);
      expect(c.resultFor('p'), isNull, reason: 'partial is no calc point');
    });

    test('partial refuels before the first full one are ignored', () {
      final c = FuelConsumption.of([
        refuel('p', 1, 9800, 15, full: false),
        refuel('a', 2, 10000, 40),
        refuel('b', 10, 10500, 25),
      ]);
      expect(c.results.single.liters, 25);
    });

    test('ending on a partial refuel gives no new result', () {
      final c = FuelConsumption.of([
        refuel('a', 1, 10000, 40),
        refuel('p', 5, 10300, 10, full: false),
      ]);
      expect(c.latest, isNull);
    });

    test('a decreased odometer invalidates the segment and is no start', () {
      final c = FuelConsumption.of([
        refuel('a', 1, 10000, 40),
        refuel('d', 5, 9000, 30, confirmedDecrease: true),
        refuel('b', 10, 9500, 25),
        refuel('c', 15, 10000, 25),
      ]);
      // a→d has a decreased reading; d cannot start a segment, so b is the
      // next start point and b→c is the only result.
      expect(c.results.map((r) => '${r.fromRecordId}>${r.toRecordId}'), [
        'b>c',
      ]);
      expect(
        FuelConsumption.decreasedRecordIds([
          refuel('a', 1, 10000, 40),
          refuel('d', 5, 9000, 30, confirmedDecrease: true),
        ]),
        {'d'},
      );
    });

    test('an unconfirmed lower reading is also excluded', () {
      final c = FuelConsumption.of([
        refuel('a', 1, 10000, 40),
        refuel('b', 10, 9900, 25),
      ]);
      expect(c.latest, isNull);
    });

    test('no result when the distance is not positive', () {
      final c = FuelConsumption.of([
        refuel('a', 1, 10000, 40),
        refuel('b', 2, 10000, 20),
      ]);
      expect(c.latest, isNull);
    });

    test('trend from two results: weighted average and change', () {
      final c = FuelConsumption.of([
        refuel('a', 1, 10000, 40),
        refuel('b', 10, 10600, 40), // 15 km/L
        refuel('c', 20, 11200, 30), // 20 km/L
      ]);
      final t = c.trend!;
      expect(t.results, hasLength(2));
      expect(t.latest.toRecordId, 'c');
      expect(t.previous.toRecordId, 'b');
      expect(t.averageKmPerLiter, closeTo(1200 / 70, 1e-9));
      expect(t.changePercent, closeTo(33.333, 0.001));
    });

    test('same-day refuels are ordered by odometer', () {
      final c = FuelConsumption.of([
        refuel('b', 1, 10400, 20),
        refuel('a', 1, 10000, 40),
      ]);
      expect(c.latest!.fromRecordId, 'a');
      expect(c.latest!.kmPerLiter, 20);
    });
  });

  group('FuelValidators', () {
    test('liters and amount must be positive numbers', () {
      expect(FuelValidators.liters(''), FuelFieldError.litersRequired);
      expect(FuelValidators.liters('0'), FuelFieldError.litersNotPositive);
      expect(FuelValidators.liters('-3'), FuelFieldError.litersNotPositive);
      expect(FuelValidators.liters('abc'), FuelFieldError.litersInvalid);
      expect(FuelValidators.liters('40,5'), isNull);
      expect(FuelValidators.liters('1000.01'), FuelFieldError.litersTooLarge);
      expect(FuelValidators.amount('0'), FuelFieldError.amountNotPositive);
      expect(FuelValidators.amount('-1'), FuelFieldError.amountNotPositive);
      expect(
        FuelValidators.amount('12.345'),
        FuelFieldError.amountTooManyDecimals,
      );
      expect(FuelValidators.amount('\u20AA 280.50'), isNull);
    });

    test('odometer is a required whole number', () {
      expect(FuelValidators.odometer(''), FuelFieldError.odometerRequired);
      expect(FuelValidators.odometer('12.5'), FuelFieldError.odometerInvalid);
      expect(
        FuelValidators.odometer('2000001'),
        FuelFieldError.odometerTooLarge,
      );
      expect(FuelValidators.odometer('52000'), isNull);
    });

    test('date is required and not in the future', () {
      final now = DateTime(2026, 12, 14, 10);
      expect(FuelValidators.date(null), FuelFieldError.dateRequired);
      expect(
        FuelValidators.date(DateTime(2026, 12, 15), now: now),
        FuelFieldError.dateInFuture,
      );
      expect(FuelValidators.date(DateTime(2026, 12, 14), now: now), isNull);
    });

    test('time: today not later than now; another day is checked by date', () {
      final now = DateTime(2026, 12, 14, 10, 30);
      expect(FuelValidators.time(null, now: now), isNull);
      expect(
        FuelValidators.time(DateTime(2026, 12, 14, 10, 30), now: now),
        isNull,
      );
      expect(
        FuelValidators.time(DateTime(2026, 12, 14, 10, 31), now: now),
        FuelFieldError.timeInFuture,
      );
      expect(
        FuelValidators.time(DateTime(2026, 12, 13, 23, 59), now: now),
        isNull,
      );
      expect(
        FuelValidators.time(DateTime(2026, 12, 15, 1), now: now),
        isNull,
        reason: 'reported as dateInFuture',
      );
    });

    test('buildDetails parses exact values', () {
      final d = FuelValidators.buildDetails(
        refueledAt: DateTime(2026, 11, 2, 18, 30, 45),
        liters: '40,25',
        amount: '281.75',
        odometer: ' 52000 ',
        fullTank: false,
      );
      expect(d.refueledAt, DateTime(2026, 11, 2, 18, 30), reason: 'to minute');
      expect(d.date, DateTime(2026, 11, 2));
      expect(d.liters, 40.25);
      expect(d.amountAgorot, 28175);
      expect(d.odometerKm, 52000);
      expect(d.fullTank, isFalse);
      expect(FuelValidators.litersInputText(40.25), '40.25');
    });
  });

  test('FuelMapper round trip', () {
    final r = refuel('a', 3, 10000, 40.5, full: false, confirmedDecrease: true);
    final map = {...FuelMapper.toMap(r.details), 'vehicleId': 'v1'};
    expect(map['date'], '2026-11-03');
    expect(map['time'], '00:00');
    final back = FuelMapper.fromMap('a', map)!;
    expect(back.details, r.details);
    expect(back.vehicleId, 'v1');
    expect(FuelMapper.fromMap('x', {'date': 'bad'}), isNull);

    final timed = FuelDetails(
      refueledAt: DateTime(2026, 11, 3, 7, 5),
      liters: 30,
      amountAgorot: 20000,
      odometerKm: 10000,
    );
    final timedMap = FuelMapper.toMap(timed);
    expect(timedMap['time'], '07:05');
    expect(FuelMapper.fromMap('t', timedMap)!.details, timed);
    // The time is required; no date-only fallback.
    for (final time in [null, '', '7:05', '24:00', '12:60', 705]) {
      expect(
        FuelMapper.fromMap('t', {...timedMap, 'time': time}),
        isNull,
        reason: '$time',
      );
    }
  });
}
