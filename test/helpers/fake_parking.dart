import 'dart:async';

import 'package:car_care/features/find_my_car/application/parking_notifications.dart';
import 'package:car_care/features/find_my_car/domain/parking_notification.dart';
import 'package:car_care/features/find_my_car/domain/parking_repository.dart';
import 'package:car_care/features/find_my_car/domain/parking_spot.dart';
import 'package:car_care/features/reminders/application/reminder_notifier.dart';
import 'package:car_care/shared/data/data_failure.dart';

/// In-memory [ParkingRepository] that behaves like the server: one spot per
/// account, the time saved is the "server's", and the live stream shows
/// what the server holds.
class FakeParkingRepository implements ParkingRepository {
  FakeParkingRepository({this.autoEmit = true});

  /// Whether every confirmed change is pushed to the live stream at once.
  bool autoEmit;

  /// Whether a new watcher receives what the server holds right away, as
  /// Firestore's first snapshot (app-level tests).
  bool emitOnWatch = false;

  final Map<String, ParkingSpot?> server = {};
  final StreamController<ParkingSpot?> _live = StreamController.broadcast();
  int watchCalls = 0;

  /// The accounts watched, in order.
  final List<String> watchedOwners = [];

  /// Whether a controller is listening now.
  bool get isWatched => _live.hasListener;
  int saveCalls = 0;
  int updateCalls = 0;
  int deleteCalls = 0;

  /// The next write fails with this.
  DataFailure? failNext;

  /// With [failNext]: the server applies the write anyway (a late commit),
  /// without pushing it to the live stream.
  bool applyDespiteFailure = false;

  /// While set, writes wait for it.
  Completer<void>? hold;

  var _serverTime = DateTime(2026, 12, 29, 17);

  /// The "server's" time of the next new spot.
  DateTime nextSavedAt() =>
      _serverTime = _serverTime.add(const Duration(seconds: 1));

  /// Pushes what the server holds for [ownerId] to the live stream.
  void emit(String ownerId) => _live.add(server[ownerId]);

  void emitError(DataFailure failure) => _live.addError(DataException(failure));

  @override
  Stream<ParkingSpot?> watchSpot(String ownerId) {
    watchCalls++;
    watchedOwners.add(ownerId);
    if (emitOnWatch) scheduleMicrotask(() => emit(ownerId));
    return _live.stream;
  }

  Future<void> _write(String ownerId, void Function() change) async {
    await hold?.future;
    final failure = failNext;
    failNext = null;
    if (failure != null) {
      if (applyDespiteFailure) change();
      throw DataException(failure);
    }
    change();
    if (autoEmit) emit(ownerId);
  }

  @override
  Future<void> saveNewSpot(String ownerId, ParkingSpot spot) {
    saveCalls++;
    return _write(ownerId, () {
      server[ownerId] = ParkingSpot(
        savedAt: nextSavedAt(),
        location: spot.location,
        accuracyMeters: spot.accuracyMeters,
        note: spot.note,
        endTime: spot.endTime,
        reminderMinutes: spot.reminderMinutes,
      );
    });
  }

  @override
  Future<void> updateSpot(String ownerId, ParkingSpot spot) {
    updateCalls++;
    final current = server[ownerId];
    if (current == null || current.savedAt != spot.savedAt) {
      return Future.error(const DataException(DataFailure.notFound));
    }
    return _write(ownerId, () {
      server[ownerId] = ParkingSpot(
        savedAt: current.savedAt,
        location: current.location,
        accuracyMeters: current.accuracyMeters,
        note: spot.note,
        endTime: spot.endTime,
        reminderMinutes: spot.reminderMinutes,
      );
    });
  }

  @override
  Future<void> deleteSpot(String ownerId, {DateTime? savedAt}) {
    deleteCalls++;
    final current = server[ownerId];
    if (current != null && savedAt != null && current.savedAt != savedAt) {
      return Future.error(const DataException(DataFailure.notFound));
    }
    return _write(ownerId, () => server[ownerId] = null);
  }

  Future<void> dispose() => _live.close();
}

/// In-memory [ParkingReminderMarkers]: the device's preferences.
class FakeParkingReminderMarkers implements ParkingReminderMarkers {
  final Map<String, ParkingReminderMarker> markers = {};

  @override
  Future<ParkingReminderMarker?> read(String ownerId) async => markers[ownerId];

  @override
  Future<void> write(String ownerId, ParkingReminderMarker marker) async =>
      markers[ownerId] = marker;

  @override
  Future<void> clear(String ownerId) async => markers.remove(ownerId);
}

/// Texts without the location or the note, as the app's must be.
class FakeParkingNotificationTexts implements ParkingNotificationTexts {
  @override
  NotificationChannelTexts get channel =>
      (name: 'Reminders', description: 'Reminders');

  @override
  NotificationTexts reminder(int minutesBefore) =>
      (title: 'Parking ends soon', body: 'In $minutesBefore minutes');
}
