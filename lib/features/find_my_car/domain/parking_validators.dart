import '../../../shared/formatting/text_limit.dart';
import 'parking_spot.dart';

/// Field errors of a parking spot (FMC PRD §9.1, FMC-FR-04 to FR-06).
enum ParkingFieldError {
  /// Only one of latitude and longitude.
  coordinatesIncomplete,

  /// Not a number from -90 to 90.
  latitudeInvalid,

  /// Not a number from -180 to 180.
  longitudeInvalid,

  /// Not a positive number of metres, or above
  /// [ParkingValidators.maxAccuracyMeters].
  accuracyInvalid,

  /// An accuracy without a location.
  accuracyWithoutLocation,

  /// A note-only spot needs a note (FMC-FR-04, FMC-AC-06).
  noteRequired,

  /// More than [ParkingValidators.maxNoteLength] characters (FMC-FR-05).
  noteTooLong,

  /// A newly selected end time that is not in the future (FMC-AC-10).
  endTimeInPast,

  /// A reminder needs an end time.
  reminderWithoutEndTime,

  /// Not one of [ParkingReminder.options].
  reminderInvalid,

  /// A newly selected reminder whose time has already passed (FMC-FR-06).
  reminderPassed,
}

/// Pure validation for the parking spot.
///
/// Two levels:
/// * [stored]: the rules every spot keeps, with no clock. A saved spot whose
///   end time or reminder has passed stays valid, so it is still read and
///   shown until "Found" (FMC-FR-08, FMC-AC-14).
/// * [save]: [stored] plus the time rules, applied only to an end time or a
///   reminder the user newly selected.
abstract final class ParkingValidators {
  /// FMC-FR-05, FMC-AC-08.
  static const int maxNoteLength = 100;

  /// A technical bound (100 km), so the stored value is always a finite
  /// number; a device reports far less.
  static const double maxAccuracyMeters = 100000;

  /// The length of a note once stored (trimmed), as `firestore.rules`
  /// counts it: UTF-16 code units ([TextLimit]). A Hebrew letter counts 1,
  /// most emoji count 2.
  static int noteLength(String? text) => TextLimit.storedLength(text);

  /// The note as stored: trimmed, or null when empty.
  static String? normalizeNote(String? text) {
    final trimmed = text?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Latitude and longitude: both or neither.
  static ParkingFieldError? coordinates(double? latitude, double? longitude) {
    if (latitude == null && longitude == null) return null;
    if (latitude == null || longitude == null) {
      return ParkingFieldError.coordinatesIncomplete;
    }
    if (!latitude.isFinite || latitude < -90 || latitude > 90) {
      return ParkingFieldError.latitudeInvalid;
    }
    if (!longitude.isFinite || longitude < -180 || longitude > 180) {
      return ParkingFieldError.longitudeInvalid;
    }
    return null;
  }

  /// Optional; in metres, and only with a location.
  static ParkingFieldError? accuracy(
    double? meters, {
    required bool hasLocation,
  }) {
    if (meters == null) return null;
    if (!hasLocation) return ParkingFieldError.accuracyWithoutLocation;
    if (!meters.isFinite || meters <= 0 || meters > maxAccuracyMeters) {
      return ParkingFieldError.accuracyInvalid;
    }
    return null;
  }

  /// Optional with a location, required without one; checked after
  /// trimming.
  static ParkingFieldError? note(String? text, {required bool hasLocation}) {
    final value = normalizeNote(text);
    if (value == null) {
      return hasLocation ? null : ParkingFieldError.noteRequired;
    }
    return TextLimit.fits(value, maxNoteLength)
        ? null
        : ParkingFieldError.noteTooLong;
  }

  /// A newly selected end time must be in the future (FMC-FR-06).
  static ParkingFieldError? endTime(DateTime? value, {DateTime? now}) {
    if (value == null) return null;
    return value.isAfter(now ?? DateTime.now())
        ? null
        : ParkingFieldError.endTimeInPast;
  }

  /// The reminder's own rules, without the clock.
  static ParkingFieldError? reminderOption(int? minutes, {DateTime? endTime}) {
    if (minutes == null) return null;
    if (endTime == null) return ParkingFieldError.reminderWithoutEndTime;
    return ParkingReminder.options.contains(minutes)
        ? null
        : ParkingFieldError.reminderInvalid;
  }

  /// A newly selected reminder: a valid option whose time is still ahead
  /// (FMC-FR-06).
  static ParkingFieldError? reminder(
    int? minutes, {
    DateTime? endTime,
    DateTime? now,
  }) {
    final error = reminderOption(minutes, endTime: endTime);
    if (error != null || minutes == null) return error;
    return endTime!
            .subtract(Duration(minutes: minutes))
            .isAfter(now ?? DateTime.now())
        ? null
        : ParkingFieldError.reminderPassed;
  }

  /// The rules every spot keeps, also once its end time has passed.
  static List<ParkingFieldError> stored(ParkingSpot spot) => [
    ?coordinates(spot.location?.latitude, spot.location?.longitude),
    ?accuracy(spot.accuracyMeters, hasLocation: spot.hasLocation),
    ?note(spot.note, hasLocation: spot.hasLocation),
    ?reminderOption(spot.reminderMinutes, endTime: spot.endTime),
  ];

  /// A new spot, or a change to [previous]: [stored], plus the time rules
  /// for an end time or a reminder that was newly selected. An end time or
  /// a reminder kept unchanged from [previous] is not checked against the
  /// clock, so a spot that already ended can still get a new note.
  static List<ParkingFieldError> save(
    ParkingSpot spot, {
    ParkingSpot? previous,
    DateTime? now,
  }) {
    final errors = stored(spot);
    final at = now ?? DateTime.now();
    final newEndTime = previous == null || spot.endTime != previous.endTime;
    final newReminder =
        newEndTime || spot.reminderMinutes != previous.reminderMinutes;
    if (newEndTime) {
      final error = endTime(spot.endTime, now: at);
      if (error != null) errors.add(error);
    }
    if (newReminder && !errors.contains(ParkingFieldError.endTimeInPast)) {
      final error = reminder(
        spot.reminderMinutes,
        endTime: spot.endTime,
        now: at,
      );
      if (error != null && !errors.contains(error)) errors.add(error);
    }
    return errors;
  }
}
