// Regression tests for the Firestore security review fixes, app side:
// calendar dates (fix 4) and text length as the server counts it (fix 3).
// The same limits are enforced by firestore.rules and covered by
// test_emulator/firestore_rules_test.dart ("fix 3" / "fix 4" groups).
import 'package:car_care/features/expenses/domain/expense.dart';
import 'package:car_care/features/fuel/domain/fuel_validators.dart';
import 'package:car_care/features/maintenance/domain/maintenance_validators.dart';
import 'package:car_care/shared/formatting/calendar_date.dart';
import 'package:car_care/shared/formatting/text_limit.dart';
import 'package:flutter_test/flutter_test.dart';

const _smile = '\u{1F600}'; // 1 character, 2 UTF-16 units
const _thumbTone = '\u{1F44D}\u{1F3FD}'; // 1 character, 4 units
const _family = '\u{1F468}‍\u{1F469}‍\u{1F467}'; // 1 character, 8 units

void main() {
  group('CalendarDate.parse rejects what the rules reject', () {
    test('impossible calendar dates', () {
      for (final value in [
        '2026-02-31',
        '2026-02-30',
        '2026-02-29',
        '2025-02-29',
        '1900-02-29',
        '2100-02-29',
        '2026-04-31',
        '2026-06-31',
        '2026-09-31',
        '2026-11-31',
        '2026-13-01',
        '2026-00-10',
        '2026-01-00',
        '2026-01-32',
      ]) {
        expect(CalendarDate.parse(value), isNull, reason: value);
      }
    });

    test('years outside 1900–9999, including year zero', () {
      for (final value in ['0000-01-01', '0001-01-01', '1899-12-31']) {
        expect(CalendarDate.parse(value), isNull, reason: value);
      }
      expect(CalendarDate.parse('1900-01-01'), DateTime(1900));
      expect(CalendarDate.parse('9999-12-31'), DateTime(9999, 12, 31));
    });

    test('malformed text', () {
      for (final value in [
        '2026-1-01',
        '26-01-01',
        '2026/01/01',
        '2026-01-01T00:00',
        ' 2026-01-01',
        '٢٠٢٦-01-01',
        '',
        'x',
      ]) {
        expect(CalendarDate.parse(value), isNull, reason: value);
      }
      expect(CalendarDate.parse(null), isNull);
      expect(CalendarDate.parse(20260101), isNull);
    });

    test('leap days and month ends that exist', () {
      expect(CalendarDate.parse('2024-02-29'), DateTime(2024, 2, 29));
      expect(CalendarDate.parse('2000-02-29'), DateTime(2000, 2, 29));
      expect(CalendarDate.parse('2026-01-31'), DateTime(2026, 1, 31));
      expect(CalendarDate.parse('2026-04-30'), DateTime(2026, 4, 30));
      expect(CalendarDate.parse('2025-12-31'), DateTime(2025, 12, 31));
    });

    test('every supported date survives format → parse', () {
      for (final d in [
        DateTime(1900),
        DateTime(2024, 2, 29),
        DateTime(2026, 12, 31),
        DateTime(9999, 12, 31),
      ]) {
        expect(CalendarDate.parse(CalendarDate.format(d)), d);
      }
    });
  });

  group('record dates', () {
    final now = DateTime(2026, 12, 14, 23, 59);

    test('maintenance: required, supported, not in the future', () {
      expect(
        MaintenanceValidators.date(null, now: now),
        MaintenanceFieldError.dateRequired,
      );
      expect(
        MaintenanceValidators.date(DateTime(1899, 12, 31), now: now),
        MaintenanceFieldError.dateInvalid,
      );
      expect(
        MaintenanceValidators.date(DateTime(0), now: now),
        MaintenanceFieldError.dateInvalid,
      );
      expect(
        MaintenanceValidators.date(DateTime(2026, 12, 15), now: now),
        MaintenanceFieldError.dateInFuture,
      );
      expect(
        MaintenanceValidators.date(DateTime(2027), now: now),
        MaintenanceFieldError.dateInFuture,
      );
      expect(
        MaintenanceValidators.date(DateTime(2026, 12, 14), now: now),
        isNull,
      );
      expect(MaintenanceValidators.date(DateTime(1900), now: now), isNull);
      expect(
        MaintenanceValidators.date(DateTime(2024, 2, 29), now: now),
        isNull,
      );
    });

    test('fuel: required, supported, not in the future', () {
      expect(FuelValidators.date(null, now: now), FuelFieldError.dateRequired);
      expect(
        FuelValidators.date(DateTime(1899, 12, 31), now: now),
        FuelFieldError.dateInvalid,
      );
      expect(
        FuelValidators.date(DateTime(2026, 12, 15), now: now),
        FuelFieldError.dateInFuture,
      );
      expect(FuelValidators.date(DateTime(2026, 12, 14), now: now), isNull);
    });

    test('expenses: required and supported; future dates allowed', () {
      expect(ExpenseValidators.date(null), ExpenseFieldError.dateRequired);
      expect(
        ExpenseValidators.date(DateTime(1899, 12, 31)),
        ExpenseFieldError.dateInvalid,
      );
      expect(
        ExpenseValidators.date(DateTime(10000)),
        ExpenseFieldError.dateInvalid,
      );
      expect(ExpenseValidators.date(DateTime(2030, 6, 1)), isNull);
      expect(ExpenseValidators.date(DateTime(2024, 2, 29)), isNull);
    });
  });

  group('TextLimit counts like firestore.rules (UTF-16 code units)', () {
    test('letters in English, Hebrew and Arabic count 1', () {
      expect(TextLimit.storedLength('Oil change'), 10);
      expect(TextLimit.storedLength('החלפת שמן'), 9);
      expect(TextLimit.storedLength('تغيير زيت'), 9);
    });

    test('emoji count 2 or more', () {
      expect(TextLimit.storedLength(_smile), 2);
      expect(TextLimit.storedLength(_thumbTone), 4);
      expect(TextLimit.storedLength(_family), 8);
      expect(TextLimit.storedLength('ok $_smile'), 5);
    });

    test('surrounding spaces are not stored, so they do not count', () {
      expect(TextLimit.storedLength('  abc \n'), 3);
      expect(TextLimit.storedLength(null), 0);
    });
  });

  group('expense note limit (100)', () {
    String? check(String text) => ExpenseValidators.note(text)?.name;
    const tooLong = 'noteTooLong';

    test('English, Hebrew and Arabic: 100 accepted, 101 rejected', () {
      for (final letter in ['a', 'א', 'ع']) {
        expect(check(letter * 100), isNull, reason: letter);
        expect(check(letter * 101), tooLong, reason: letter);
      }
    });

    test('emoji and mixed text', () {
      expect(check(_smile * 50), isNull);
      expect(check(_smile * 51), tooLong, reason: '51 characters, 102 units');
      expect(check('${'a' * 98}$_smile'), isNull);
      expect(check('${'a' * 99}$_smile'), tooLong);
      expect(check('${'א' * 96}$_thumbTone'), isNull);
      expect(check('${'א' * 97}$_thumbTone'), tooLong);
      expect(check(_family * 12), isNull);
      expect(check(_family * 13), tooLong);
      expect(check(''), isNull);
    });
  });

  group('maintenance description limit (500)', () {
    String? check(String text) => MaintenanceValidators.description(text)?.name;
    const tooLong = 'descriptionTooLong';

    test('English, Hebrew and Arabic: 500 accepted, 501 rejected', () {
      for (final letter in ['a', 'א', 'ع']) {
        expect(check(letter * 500), isNull, reason: letter);
        expect(check(letter * 501), tooLong, reason: letter);
      }
    });

    test('emoji and mixed text', () {
      expect(check(_smile * 250), isNull);
      expect(check(_smile * 251), tooLong);
      expect(check('${'ع' * 498}$_smile'), isNull);
      expect(check('${'ع' * 499}$_smile'), tooLong);
    });
  });
}
