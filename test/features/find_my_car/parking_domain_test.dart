// Find My Car: the ParkingSpot model, the reminder options and validation.
// Traceability: FMC PRD §9.1, FMC-FR-03/04/05/06/08/12/15,
// FMC-AC-06, 08, 10, 14.
import 'package:car_care/features/find_my_car/domain/parking_spot.dart';
import 'package:car_care/features/find_my_car/domain/parking_validators.dart';
import 'package:car_care/shared/location/geo_point.dart';
import 'package:flutter_test/flutter_test.dart';

final DateTime now = DateTime(2026, 12, 29, 17, 0);
const GeoPoint here = GeoPoint(32.0853, 34.7818);

ParkingSpot spot({
  GeoPoint? location = here,
  double? accuracy = 10,
  String? note,
  DateTime? endTime,
  int? reminder,
}) => ParkingSpot(
  savedAt: now.subtract(const Duration(minutes: 5)),
  location: location,
  accuracyMeters: accuracy,
  note: note,
  endTime: endTime,
  reminderMinutes: reminder,
);

DateTime inMinutes(int minutes) => now.add(Duration(minutes: minutes));

void main() {
  group('ParkingSpot', () {
    test('a spot with a location', () {
      final s = spot();
      expect(s.hasLocation, isTrue);
      expect(s.canDeleteNote, isTrue);
      expect(s.reminderAt, isNull);
      expect(s.remaining(now), isNull);
      expect(s.hasEnded(now), isFalse);
    });

    test('a note-only spot keeps its note (FMC-FR-05)', () {
      final s = spot(location: null, accuracy: null, note: 'Level -2, B14');
      expect(s.hasLocation, isFalse);
      expect(s.canDeleteNote, isFalse);
      expect(s.isApproximate, isFalse);
    });

    test('approximate only when worse than 50 m (FMC-FR-03)', () {
      expect(spot(accuracy: 50).isApproximate, isFalse);
      expect(spot(accuracy: 50.1).isApproximate, isTrue);
      expect(spot(accuracy: 1200).isApproximate, isTrue);
      expect(spot(accuracy: null).isApproximate, isFalse);
    });

    test('time left, ended and reminder time (FMC-FR-06, FR-08)', () {
      final s = spot(endTime: inMinutes(30), reminder: 15);
      expect(s.reminderAt, inMinutes(15));
      expect(s.remaining(now), const Duration(minutes: 30));
      expect(s.hasEnded(now), isFalse);
      expect(s.hasEnded(inMinutes(30)), isTrue);
      expect(s.remaining(inMinutes(30)), Duration.zero);
      expect(s.remaining(inMinutes(90)), Duration.zero);
      expect(s.hasEnded(inMinutes(29)), isFalse);
    });

    test('copyWith changes and clears the editable details', () {
      final s = spot(note: 'a', endTime: inMinutes(30), reminder: 15);
      expect(s.copyWith(note: 'b').note, 'b');
      expect(s.copyWith(clearNote: true).note, isNull);
      final noReminder = s.copyWith(clearReminder: true);
      expect(noReminder.endTime, inMinutes(30));
      expect(noReminder.reminderMinutes, isNull);
      final noSchedule = s.copyWith(clearSchedule: true);
      expect(noSchedule.endTime, isNull);
      expect(noSchedule.reminderMinutes, isNull);
      expect(noSchedule.savedAt, s.savedAt);
      expect(noSchedule.location, s.location);
      expect(noSchedule.accuracyMeters, s.accuracyMeters);
    });

    test('equality', () {
      expect(spot(note: 'a'), spot(note: 'a'));
      expect(spot(note: 'a').hashCode, spot(note: 'a').hashCode);
      expect(spot(note: 'a'), isNot(spot(note: 'b')));
      expect(spot(), isNot(spot(location: const GeoPoint(32.0853, 34.7))));
      expect(spot(), isNot(spot(location: null)));
    });
  });

  group('ParkingReminder', () {
    test('options and default (FMC-FR-06)', () {
      expect(ParkingReminder.options, [5, 10, 15, 30]);
      expect(ParkingReminder.defaultMinutes, 15);
    });

    test('only reminders still ahead are available', () {
      expect(ParkingReminder.available(inMinutes(60), now: now), [
        5,
        10,
        15,
        30,
      ]);
      // A reminder exactly now has already passed.
      expect(ParkingReminder.available(inMinutes(30), now: now), [5, 10, 15]);
      expect(ParkingReminder.available(inMinutes(16), now: now), [5, 10, 15]);
      expect(ParkingReminder.available(inMinutes(15), now: now), [5, 10]);
      expect(ParkingReminder.available(inMinutes(6), now: now), [5]);
      expect(ParkingReminder.available(inMinutes(5), now: now), isEmpty);
      expect(ParkingReminder.available(inMinutes(-10), now: now), isEmpty);
    });

    test('the default is 15 only while it is available', () {
      expect(ParkingReminder.defaultFor(inMinutes(16), now: now), 15);
      expect(ParkingReminder.defaultFor(inMinutes(15), now: now), isNull);
      expect(ParkingReminder.defaultFor(inMinutes(-1), now: now), isNull);
    });
  });

  group('coordinates', () {
    test('both or neither', () {
      expect(ParkingValidators.coordinates(null, null), isNull);
      expect(ParkingValidators.coordinates(32.1, 34.8), isNull);
      expect(
        ParkingValidators.coordinates(32.1, null),
        ParkingFieldError.coordinatesIncomplete,
      );
      expect(
        ParkingValidators.coordinates(null, 34.8),
        ParkingFieldError.coordinatesIncomplete,
      );
    });

    test('latitude boundaries', () {
      expect(ParkingValidators.coordinates(90, 0), isNull);
      expect(ParkingValidators.coordinates(-90, 0), isNull);
      expect(ParkingValidators.coordinates(0, 0), isNull);
      for (final bad in [90.0001, -90.0001, double.nan, double.infinity]) {
        expect(
          ParkingValidators.coordinates(bad, 0),
          ParkingFieldError.latitudeInvalid,
          reason: '$bad',
        );
      }
    });

    test('longitude boundaries', () {
      expect(ParkingValidators.coordinates(0, 180), isNull);
      expect(ParkingValidators.coordinates(0, -180), isNull);
      for (final bad in [180.0001, -180.0001, double.nan, -double.infinity]) {
        expect(
          ParkingValidators.coordinates(0, bad),
          ParkingFieldError.longitudeInvalid,
          reason: '$bad',
        );
      }
    });
  });

  group('accuracy', () {
    test('optional, positive, only with a location', () {
      expect(ParkingValidators.accuracy(null, hasLocation: true), isNull);
      expect(ParkingValidators.accuracy(null, hasLocation: false), isNull);
      expect(ParkingValidators.accuracy(0.1, hasLocation: true), isNull);
      expect(ParkingValidators.accuracy(5000, hasLocation: true), isNull);
      expect(ParkingValidators.accuracy(100000, hasLocation: true), isNull);
      for (final bad in [0.0, -1.0, 100000.1, double.nan, double.infinity]) {
        expect(
          ParkingValidators.accuracy(bad, hasLocation: true),
          ParkingFieldError.accuracyInvalid,
          reason: '$bad',
        );
      }
      expect(
        ParkingValidators.accuracy(10, hasLocation: false),
        ParkingFieldError.accuracyWithoutLocation,
      );
    });
  });

  group('note (FMC-FR-04, FR-05)', () {
    test('optional with a location', () {
      expect(ParkingValidators.note(null, hasLocation: true), isNull);
      expect(ParkingValidators.note('', hasLocation: true), isNull);
      expect(ParkingValidators.note('   ', hasLocation: true), isNull);
    });

    test('required without a location (FMC-AC-06)', () {
      for (final empty in [null, '', '  \n\t ']) {
        expect(
          ParkingValidators.note(empty, hasLocation: false),
          ParkingFieldError.noteRequired,
          reason: '"$empty"',
        );
      }
      expect(
        ParkingValidators.note('Level -2, B14', hasLocation: false),
        isNull,
      );
    });

    test('100 characters is accepted, 101 is not (FMC-AC-08)', () {
      expect(ParkingValidators.note('a' * 100, hasLocation: true), isNull);
      expect(
        ParkingValidators.note('a' * 101, hasLocation: true),
        ParkingFieldError.noteTooLong,
      );
      expect(ParkingValidators.note('ק' * 100, hasLocation: false), isNull);
      expect(
        ParkingValidators.note('ק' * 101, hasLocation: false),
        ParkingFieldError.noteTooLong,
      );
    });

    test('surrounding spaces are not counted', () {
      expect(
        ParkingValidators.note('  ${'a' * 100}  ', hasLocation: true),
        isNull,
      );
      expect(ParkingValidators.normalizeNote('  B14 \n'), 'B14');
      expect(ParkingValidators.normalizeNote('   '), isNull);
      expect(ParkingValidators.normalizeNote(null), isNull);
    });

    // Counted as firestore.rules counts (UTF-16 code units); the same
    // cases run against the emulator in test_emulator.
    test('emoji count as the rules count them', () {
      const car = '\u{1F697}'; // 2 units
      const thumb = '\u{1F44D}\u{1F3FD}'; // with a skin tone: 4 units
      expect(ParkingValidators.noteLength(car), 2);
      expect(ParkingValidators.noteLength(thumb), 4);
      expect(ParkingValidators.noteLength('  B14  '), 3);
      expect(ParkingValidators.note(car * 50, hasLocation: true), isNull);
      expect(
        ParkingValidators.note(car * 51, hasLocation: true),
        ParkingFieldError.noteTooLong,
      );
      expect(
        ParkingValidators.note('${'a' * 98}$car', hasLocation: true),
        isNull,
      );
      expect(
        ParkingValidators.note('${'a' * 99}$car', hasLocation: true),
        ParkingFieldError.noteTooLong,
      );
      expect(ParkingValidators.note(thumb * 25, hasLocation: false), isNull);
      expect(
        ParkingValidators.note(thumb * 26, hasLocation: false),
        ParkingFieldError.noteTooLong,
      );
    });
  });

  group('end time (FMC-FR-06)', () {
    test('optional', () {
      expect(ParkingValidators.endTime(null, now: now), isNull);
    });

    test('must be in the future', () {
      expect(
        ParkingValidators.endTime(
          now.add(const Duration(seconds: 1)),
          now: now,
        ),
        isNull,
      );
      expect(
        ParkingValidators.endTime(now, now: now),
        ParkingFieldError.endTimeInPast,
      );
      // FMC-AC-10: at 17:40 the end is set to 17:30 the same day.
      expect(
        ParkingValidators.endTime(
          DateTime(2026, 12, 29, 17, 30),
          now: DateTime(2026, 12, 29, 17, 40),
        ),
        ParkingFieldError.endTimeInPast,
      );
    });
  });

  group('reminder (FMC-FR-06)', () {
    test('optional', () {
      expect(ParkingValidators.reminder(null, now: now), isNull);
      expect(
        ParkingValidators.reminder(null, endTime: inMinutes(60), now: now),
        isNull,
      );
    });

    test('only 5, 10, 15 or 30 minutes', () {
      for (final ok in ParkingReminder.options) {
        expect(
          ParkingValidators.reminder(ok, endTime: inMinutes(60), now: now),
          isNull,
          reason: '$ok',
        );
      }
      for (final bad in [0, -5, 1, 14, 16, 20, 31, 60]) {
        expect(
          ParkingValidators.reminder(bad, endTime: inMinutes(120), now: now),
          ParkingFieldError.reminderInvalid,
          reason: '$bad',
        );
      }
    });

    test('needs an end time', () {
      expect(
        ParkingValidators.reminder(15, now: now),
        ParkingFieldError.reminderWithoutEndTime,
      );
      expect(
        ParkingValidators.reminderOption(15),
        ParkingFieldError.reminderWithoutEndTime,
      );
    });

    test('a reminder already due is rejected', () {
      expect(
        ParkingValidators.reminder(15, endTime: inMinutes(16), now: now),
        isNull,
      );
      expect(
        ParkingValidators.reminder(15, endTime: inMinutes(15), now: now),
        ParkingFieldError.reminderPassed,
      );
      expect(
        ParkingValidators.reminder(30, endTime: inMinutes(20), now: now),
        ParkingFieldError.reminderPassed,
      );
    });
  });

  group('stored spot', () {
    test('valid spots', () {
      expect(ParkingValidators.stored(spot()), isEmpty);
      expect(
        ParkingValidators.stored(
          spot(location: null, accuracy: null, note: 'B14'),
        ),
        isEmpty,
      );
      expect(
        ParkingValidators.stored(
          spot(note: 'B14', endTime: inMinutes(60), reminder: 15),
        ),
        isEmpty,
      );
    });

    test('an ended spot stays valid until Found (FMC-AC-14)', () {
      final ended = spot(endTime: inMinutes(-60), reminder: 30);
      expect(ParkingValidators.stored(ended), isEmpty);
      expect(ended.hasEnded(now), isTrue);
    });

    test('invalid combinations', () {
      expect(ParkingValidators.stored(spot(location: null, accuracy: null)), [
        ParkingFieldError.noteRequired,
      ]);
      expect(ParkingValidators.stored(spot(location: null, note: 'B14')), [
        ParkingFieldError.accuracyWithoutLocation,
      ]);
      expect(ParkingValidators.stored(spot(reminder: 15)), [
        ParkingFieldError.reminderWithoutEndTime,
      ]);
      expect(
        ParkingValidators.stored(spot(endTime: inMinutes(60), reminder: 20)),
        [ParkingFieldError.reminderInvalid],
      );
      expect(ParkingValidators.stored(spot(location: const GeoPoint(91, 0))), [
        ParkingFieldError.latitudeInvalid,
      ]);
      expect(ParkingValidators.stored(spot(accuracy: 0)), [
        ParkingFieldError.accuracyInvalid,
      ]);
      expect(
        ParkingValidators.stored(
          spot(location: null, accuracy: 5, note: 'a' * 101, reminder: 5),
        ),
        [
          ParkingFieldError.accuracyWithoutLocation,
          ParkingFieldError.noteTooLong,
          ParkingFieldError.reminderWithoutEndTime,
        ],
      );
    });
  });

  group('save', () {
    test('a new spot with a future end time and reminder', () {
      expect(
        ParkingValidators.save(
          spot(endTime: inMinutes(60), reminder: 15),
          now: now,
        ),
        isEmpty,
      );
    });

    test('a new spot with a past end time is rejected', () {
      expect(ParkingValidators.save(spot(endTime: inMinutes(-1)), now: now), [
        ParkingFieldError.endTimeInPast,
      ]);
      // The reminder of a past end time is not reported again.
      expect(
        ParkingValidators.save(
          spot(endTime: inMinutes(-1), reminder: 15),
          now: now,
        ),
        [ParkingFieldError.endTimeInPast],
      );
    });

    test('a new spot with a reminder already due is rejected', () {
      expect(
        ParkingValidators.save(
          spot(endTime: inMinutes(10), reminder: 15),
          now: now,
        ),
        [ParkingFieldError.reminderPassed],
      );
    });

    test('an ended spot can still change its note', () {
      final ended = spot(note: 'a', endTime: inMinutes(-60), reminder: 15);
      expect(
        ParkingValidators.save(
          ended.copyWith(note: 'b'),
          previous: ended,
          now: now,
        ),
        isEmpty,
      );
    });

    test('a reminder now due is kept while unchanged', () {
      final s = spot(endTime: inMinutes(10), reminder: 15);
      expect(
        ParkingValidators.save(
          s.copyWith(note: 'b'),
          previous: s,
          now: now,
        ),
        isEmpty,
      );
    });

    test('an ended spot can remove its end time', () {
      final ended = spot(endTime: inMinutes(-60), reminder: 15);
      expect(
        ParkingValidators.save(
          ended.copyWith(clearSchedule: true),
          previous: ended,
          now: now,
        ),
        isEmpty,
      );
    });

    test('a newly selected end time is checked against the clock', () {
      final s = spot(endTime: inMinutes(60));
      expect(
        ParkingValidators.save(
          s.copyWith(endTime: inMinutes(-5)),
          previous: s,
          now: now,
        ),
        [ParkingFieldError.endTimeInPast],
      );
      expect(
        ParkingValidators.save(
          s.copyWith(endTime: inMinutes(90)),
          previous: s,
          now: now,
        ),
        isEmpty,
      );
    });

    test('a newly selected reminder is checked against the clock', () {
      final s = spot(endTime: inMinutes(20));
      expect(
        ParkingValidators.save(
          s.copyWith(reminderMinutes: 30),
          previous: s,
          now: now,
        ),
        [ParkingFieldError.reminderPassed],
      );
      expect(
        ParkingValidators.save(
          s.copyWith(reminderMinutes: 15),
          previous: s,
          now: now,
        ),
        isEmpty,
      );
    });

    test('adding a reminder to an ended spot is rejected', () {
      final ended = spot(endTime: inMinutes(-60));
      expect(
        ParkingValidators.save(
          ended.copyWith(reminderMinutes: 5),
          previous: ended,
          now: now,
        ),
        [ParkingFieldError.reminderPassed],
      );
    });

    test('a changed end time re-checks the kept reminder', () {
      final s = spot(endTime: inMinutes(60), reminder: 30);
      expect(
        ParkingValidators.save(
          s.copyWith(endTime: inMinutes(20)),
          previous: s,
          now: now,
        ),
        [ParkingFieldError.reminderPassed],
      );
    });

    test('structural errors are reported with the time errors', () {
      expect(
        ParkingValidators.save(
          spot(location: null, accuracy: null, endTime: inMinutes(-1)),
          now: now,
        ),
        [ParkingFieldError.noteRequired, ParkingFieldError.endTimeInPast],
      );
    });
  });
}
