import 'package:flutter/foundation.dart';

import 'parking_spot.dart';

/// The parking reminder notification (FMC-FR-06, FR-07): one at most,
/// before the end time.
abstract final class ParkingNotification {
  /// Reserved for the parking reminder.
  ///
  /// Service reminders use 0 to 2^31-1 (`ReminderSchedule.notificationId`),
  /// and their sync only touches ids from 0 up. The debug test switch uses
  /// -1, -101 to -110, -201 to -210 and -301, and its "clear" leaves this
  /// id alone. Scheduling it again replaces it, so there is never a second
  /// parking notification.
  static const int id = -7001;

  static const String _prefix = 'parking';

  /// Names only the account (to open FMC-SCR-01 for the right user); never
  /// the location or the note (FMC-NFR-05).
  static String payload(String ownerId) =>
      '$_prefix/${Uri.encodeComponent(ownerId)}';

  /// The account of a parking payload; `null` for anything else.
  static String? ownerOf(String? payload) {
    if (payload == null) return null;
    final parts = payload.split('/');
    if (parts.length != 2 || parts.first != _prefix) return null;
    try {
      final owner = Uri.decodeComponent(parts.last);
      return owner.isEmpty ? null : owner;
    } on FormatException {
      // A malformed escape, e.g. '%E0'.
      return null;
    } on ArgumentError {
      return null;
    }
  }
}

/// Kept on the device, per account, when the user selected the parking
/// reminder on this device (FMC-FR-07: the notification arrives only on
/// the device where it was set; FMC-FR-14: restored there after signing
/// in again).
///
/// It names the spot (its time saved) and the schedule chosen, never the
/// location or the note. It applies only while the spot still has exactly
/// that schedule: a change on another device moves the reminder there.
@immutable
class ParkingReminderMarker {
  const ParkingReminderMarker({
    required this.savedAt,
    required this.endTime,
    required this.minutes,
  });

  /// The marker for [spot]'s reminder; `null` without one.
  static ParkingReminderMarker? of(ParkingSpot spot) =>
      spot.endTime == null || spot.reminderMinutes == null
      ? null
      : ParkingReminderMarker(
          savedAt: spot.savedAt,
          endTime: spot.endTime!,
          minutes: spot.reminderMinutes!,
        );

  final DateTime savedAt;
  final DateTime endTime;
  final int minutes;

  /// Whether it is for [spot] (the same spot, whatever its schedule).
  bool isFor(ParkingSpot spot) => spot.savedAt == savedAt;

  /// Whether [spot] still has the schedule chosen on this device.
  bool matches(ParkingSpot spot) =>
      isFor(spot) && spot.endTime == endTime && spot.reminderMinutes == minutes;

  String encode() => [
    savedAt.microsecondsSinceEpoch,
    endTime.microsecondsSinceEpoch,
    minutes,
  ].join('|');

  /// `null` when [text] is not a marker.
  static ParkingReminderMarker? decode(String? text) {
    final parts = text?.split('|');
    if (parts == null || parts.length != 3) return null;
    final saved = int.tryParse(parts[0]);
    final end = int.tryParse(parts[1]);
    final minutes = int.tryParse(parts[2]);
    if (saved == null || end == null || minutes == null) return null;
    return ParkingReminderMarker(
      savedAt: DateTime.fromMicrosecondsSinceEpoch(saved),
      endTime: DateTime.fromMicrosecondsSinceEpoch(end),
      minutes: minutes,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ParkingReminderMarker &&
      other.savedAt == savedAt &&
      other.endTime == endTime &&
      other.minutes == minutes;

  @override
  int get hashCode => Object.hash(savedAt, endTime, minutes);
}

/// Where the markers are kept on the device, one per account.
abstract interface class ParkingReminderMarkers {
  Future<ParkingReminderMarker?> read(String ownerId);
  Future<void> write(String ownerId, ParkingReminderMarker marker);
  Future<void> clear(String ownerId);
}
