import 'package:flutter/foundation.dart';

import '../../../shared/location/geo_point.dart';

/// Find My Car (FMC): the ParkingSpot entity of the FMC PRD §9.1.
///
/// One spot at most per user account (`users/{uid}/parking/current`),
/// independent of vehicles: archiving or deleting a vehicle does not touch
/// it (FMC-FR-15). It stays until the user taps "Found" (FMC-FR-12), also
/// after its end time has passed (FMC-FR-08).
///
/// The owner is the signed-in user and is given by the repository path, as
/// in the other repositories.
@immutable
class ParkingSpot {
  const ParkingSpot({
    required this.savedAt,
    this.location,
    this.accuracyMeters,
    this.note,
    this.endTime,
    this.reminderMinutes,
  });

  /// When the spot was saved; set automatically (FMC-FR-02).
  final DateTime savedAt;

  /// Where the car is. Absent for a note-only spot (FMC-FR-04), so the
  /// latitude and the longitude are always present together.
  final GeoPoint? location;

  /// The accuracy the device reported, in metres; only with a [location].
  final double? accuracyMeters;

  /// Up to 100 UTF-16 code units once trimmed, as the rules count
  /// (`ParkingValidators.maxNoteLength`); required without a
  /// [location] (FMC-FR-05).
  final String? note;

  /// When the parking ends (FMC-FR-06).
  final DateTime? endTime;

  /// The reminder, in minutes before [endTime]: one of
  /// [ParkingReminder.options]; only with an [endTime].
  final int? reminderMinutes;

  bool get hasLocation => location != null;

  /// Whether the device reported an accuracy worse than
  /// [approximateAboveMeters] (FMC-FR-03). An unknown
  /// accuracy is not reported as approximate.
  bool get isApproximate =>
      location != null &&
      accuracyMeters != null &&
      accuracyMeters! > approximateAboveMeters;

  /// FMC-FR-03: "worse than 50 m".
  static const double approximateAboveMeters = 50;

  /// A note-only spot keeps its note: it can be edited but not deleted
  /// (FMC-FR-05).
  bool get canDeleteNote => hasLocation;

  /// When the reminder is due, if one is set.
  DateTime? get reminderAt => endTime == null || reminderMinutes == null
      ? null
      : endTime!.subtract(Duration(minutes: reminderMinutes!));

  /// Whether the end time has passed ("Parking time ended", FMC-FR-08).
  bool hasEnded(DateTime now) => endTime != null && !endTime!.isAfter(now);

  /// The time left until [endTime]; zero once ended, null without one.
  Duration? remaining(DateTime now) {
    if (endTime == null) return null;
    return hasEnded(now) ? Duration.zero : endTime!.difference(now);
  }

  ParkingSpot copyWith({
    String? note,
    bool clearNote = false,
    DateTime? endTime,
    int? reminderMinutes,
    bool clearSchedule = false,
    bool clearReminder = false,
  }) => ParkingSpot(
    savedAt: savedAt,
    location: location,
    accuracyMeters: accuracyMeters,
    note: clearNote ? null : (note ?? this.note),
    endTime: clearSchedule ? null : (endTime ?? this.endTime),
    reminderMinutes: clearSchedule || clearReminder
        ? null
        : (reminderMinutes ?? this.reminderMinutes),
  );

  @override
  bool operator ==(Object other) =>
      other is ParkingSpot &&
      other.savedAt == savedAt &&
      other.location?.latitude == location?.latitude &&
      other.location?.longitude == location?.longitude &&
      other.accuracyMeters == accuracyMeters &&
      other.note == note &&
      other.endTime == endTime &&
      other.reminderMinutes == reminderMinutes;

  @override
  int get hashCode => Object.hash(
    savedAt,
    location?.latitude,
    location?.longitude,
    accuracyMeters,
    note,
    endTime,
    reminderMinutes,
  );
}

/// The reminder before the end time (FMC-FR-06).
abstract final class ParkingReminder {
  static const List<int> options = [5, 10, 15, 30];

  /// Preselected when the user turns the reminder on.
  static const int defaultMinutes = 15;

  /// The options whose reminder time is still ahead of [now]; a reminder
  /// already due is not offered (FMC-FR-06).
  static List<int> available(DateTime endTime, {DateTime? now}) {
    final at = now ?? DateTime.now();
    return [
      for (final minutes in options)
        if (endTime.subtract(Duration(minutes: minutes)).isAfter(at)) minutes,
    ];
  }

  /// [defaultMinutes] when it is still available for [endTime], otherwise
  /// null: the user then picks a shorter option or none.
  static int? defaultFor(DateTime endTime, {DateTime? now}) =>
      available(endTime, now: now).contains(defaultMinutes)
      ? defaultMinutes
      : null;
}
