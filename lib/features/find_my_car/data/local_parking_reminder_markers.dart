import 'package:shared_preferences/shared_preferences.dart';

import '../domain/parking_notification.dart';

/// [ParkingReminderMarkers] in the device's preferences, one key per
/// account. Stays after sign-out, so the reminder is restored on this
/// device when the same account signs in again (FMC-FR-14); another
/// account never reads it.
class LocalParkingReminderMarkers implements ParkingReminderMarkers {
  const LocalParkingReminderMarkers();

  static const String _prefix = 'fmc.reminderMarker.';

  static String keyOf(String ownerId) => '$_prefix$ownerId';

  @override
  Future<ParkingReminderMarker?> read(String ownerId) async =>
      ParkingReminderMarker.decode(
        (await SharedPreferences.getInstance()).getString(keyOf(ownerId)),
      );

  @override
  Future<void> write(String ownerId, ParkingReminderMarker marker) async =>
      (await SharedPreferences.getInstance()).setString(
        keyOf(ownerId),
        marker.encode(),
      );

  @override
  Future<void> clear(String ownerId) async =>
      (await SharedPreferences.getInstance()).remove(keyOf(ownerId));
}
