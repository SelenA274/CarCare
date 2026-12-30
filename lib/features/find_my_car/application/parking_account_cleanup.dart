import '../domain/parking_notification.dart';
import '../domain/parking_repository.dart';
import 'parking_controller.dart';
import 'parking_notifications.dart';

/// Find My Car's part of account deletion (FMC-FR-15, PRD FR-005): the
/// parking spot, its reminder on this device and the device's reminder
/// marker of the account.
///
/// [controller] and [notifications] are the signed-in session's, when it
/// has them: [suspend] stops them, so nothing of this session recreates
/// the spot or schedules its reminder while the account is deleted.
class ParkingAccountCleanup {
  ParkingAccountCleanup({
    required this._repository,
    required this._markers,
    this._controller,
    this._notifications,
  });

  final ParkingRepository _repository;
  final ParkingReminderMarkers _markers;
  final ParkingController? _controller;
  final ParkingNotifications? _notifications;

  /// No save, edit, removal or reminder of this session starts any more.
  /// Completes once what was already running has finished.
  Future<void> suspend() async {
    await _controller?.suspend();
    final notifications = _notifications;
    if (notifications == null) return;
    notifications.pause();
    await notifications.idle;
  }

  /// Deletes the account's spot (whichever spot is current), then its
  /// reminder and marker on this device. Throws a `DataException` when the
  /// spot could not be deleted, before anything else is removed.
  Future<void> deleteAll(String ownerId) async {
    await _repository.deleteSpot(ownerId);
    final notifications = _notifications;
    if (notifications != null) {
      await notifications.clear(ownerId);
    } else {
      // Without notifications in this session, a marker from an earlier
      // one may still be on the device.
      await _markers.clear(ownerId);
    }
  }

  /// The deletion failed: the account still exists, so its session works
  /// again.
  void resume() {
    _notifications?.resume();
    _controller?.resume();
  }
}
