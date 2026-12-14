// Exact money / decimal parsing and calendar dates shared by the
// Maintenance Log, Fuel Log and Expenses.
import 'package:car_care/shared/formatting/calendar_date.dart';
import 'package:car_care/shared/formatting/decimal_input.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Money', () {
    test('parses to exact agorot', () {
      expect(Money.parse('450').value, 45000);
      expect(Money.parse('450.5').value, 45050);
      expect(Money.parse('450,50').value, 45050);
      expect(Money.parse(' \u20AA 0.01 ').value, 1);
      expect(Money.parse('0.1').value! + Money.parse('0.2').value!, 30);
    });

    test('rejects invalid input', () {
      expect(Money.parse('').error, DecimalInputError.required);
      expect(Money.parse('1,000.00').error, DecimalInputError.invalid);
      expect(Money.parse('1e3').error, DecimalInputError.invalid);
      expect(Money.parse('1.001').error, DecimalInputError.tooManyDecimals);
      expect(Money.parse('0').error, DecimalInputError.notPositive);
      expect(Money.parse('-1').error, DecimalInputError.notPositive);
      expect(
        Money.parse('-1', allowZero: true).error,
        DecimalInputError.negative,
      );
      expect(Money.parse('0', allowZero: true).value, 0);
      expect(Money.parse('1000000.01').error, DecimalInputError.tooLarge);
      expect(Money.parse('9' * 30).error, DecimalInputError.tooLarge);
    });

    test('input text has no trailing zeros', () {
      expect(Money.toInputText(45000), '450');
      expect(Money.toInputText(45050), '450.5');
      expect(Money.toInputText(45055), '450.55');
      expect(Money.toInputText(5), '0.05');
    });
  });

  group('CalendarDate', () {
    test('format and parse YYYY-MM-DD', () {
      expect(CalendarDate.format(DateTime(2026, 3, 7)), '2026-03-07');
      expect(CalendarDate.parse('2026-03-07'), DateTime(2026, 3, 7));
      expect(CalendarDate.parse('2026-02-31'), isNull);
      expect(CalendarDate.parse('07/03/2026'), isNull);
      expect(CalendarDate.parse(20260307), isNull);
    });

    test('addMonths clamps to the end of the month', () {
      expect(
        CalendarDate.addMonths(DateTime(2027, 8, 31), 6),
        DateTime(2028, 2, 29),
      );
      expect(
        CalendarDate.addMonths(DateTime(2026, 12, 15), 1),
        DateTime(2027, 1, 15),
      );
      expect(
        CalendarDate.addMonths(DateTime(2026, 1, 15), -1),
        DateTime(2025, 12, 15),
      );
    });

    test('a month range includes its first and last day', () {
      final r = CalendarRange.month(2026, 2);
      expect(r.contains(DateTime(2026, 2, 1)), isTrue);
      expect(r.contains(DateTime(2026, 2, 28, 23, 59)), isTrue);
      expect(r.contains(DateTime(2026, 3, 1)), isFalse);
      expect(r.contains(DateTime(2026, 1, 31)), isFalse);
      expect(
        () => CalendarRange(DateTime(2026, 2, 2), DateTime(2026, 2, 1)),
        throwsArgumentError,
      );
    });
  });
}
