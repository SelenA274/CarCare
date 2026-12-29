// Find My Car in account deletion (step 10): the spot, its reminder and
// the device's marker are removed before the account; nothing of the
// session recreates them meanwhile; a failure is never reported as
// success and the session works again; vehicles never take the spot with
// them. Traceability: FMC-FR-15, PRD FR-005, REM-FR-11.
import 'dart:async';

import 'package:car_care/features/account/application/account_deletion.dart';
import 'package:car_care/features/auth/domain/auth_failure.dart';
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/features/find_my_car/application/parking_account_cleanup.dart';
import 'package:car_care/features/find_my_car/application/parking_controller.dart';
import 'package:car_care/features/find_my_car/application/parking_notifications.dart';
import 'package:car_care/features/find_my_car/domain/parking_notification.dart';
import 'package:car_care/features/find_my_car/domain/parking_spot.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/location/geo_point.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_garage_finder.dart';
import '../../helpers/fake_notifier.dart';
import '../../helpers/fake_parking.dart';
import '../../helpers/fake_vehicle_repository.dart';

const String _uid = 'u1';
const GeoPoint _here = GeoPoint(32.0853, 34.7818);
final DateTime _now = DateTime(2026, 12, 29, 17);

/// The order of the deletion's steps.
final List<String> _log = [];

class _LoggingAuth extends FakeAuthRepository {
  _LoggingAuth() : super(initialUser: const AuthUser(uid: _uid));

  @override
  Future<void> deleteAccount() {
    _log.add('account');
    return super.deleteAccount();
  }
}

class _LoggingParking extends FakeParkingRepository {
  @override
  Future<void> deleteSpot(String ownerId, {DateTime? savedAt}) {
    _log.add('parking');
    return super.deleteSpot(ownerId, savedAt: savedAt);
  }
}

class _LoggingVehicles extends FakeVehicleRepository {
  _LoggingVehicles()
    : super(
        initial: [
          testVehicle(id: 'v1', ownerId: _uid),
          testVehicle(id: 'v2', ownerId: _uid, status: VehicleStatus.archived),
        ],
      );

  @override
  Future<void> deleteVehicle({
    required String ownerId,
    required String vehicleId,
  }) {
    _log.add('vehicle');
    return super.deleteVehicle(ownerId: ownerId, vehicleId: vehicleId);
  }
}

class _LoggingNotifier extends FakeReminderNotifier {
  @override
  Future<void> cancelAll() {
    _log.add('notifications');
    return super.cancelAll();
  }
}

class _UserRecord implements UserRecordStore {
  @override
  Future<void> delete(String ownerId) async => _log.add('record');
}

class _BrokenMarkers extends FakeParkingReminderMarkers {
  @override
  Future<void> clear(String ownerId) async => throw StateError('storage');
}

void main() {
  late _LoggingAuth auth;
  late _LoggingVehicles vehicles;
  late _LoggingParking repo;
  late _LoggingNotifier notifier;
  late FakeParkingReminderMarkers markers;
  late ParkingNotifications notifications;
  late ParkingController parking;

  ParkingSpot seedWithReminder() {
    final spot = repo.server[_uid] = ParkingSpot(
      savedAt: repo.nextSavedAt(),
      location: _here,
      accuracyMeters: 8,
      note: 'B14',
      endTime: _now.add(const Duration(hours: 1)),
      reminderMinutes: 15,
    );
    markers.markers[_uid] = ParkingReminderMarker.of(spot)!;
    return spot;
  }

  /// The session as MainShell builds it, with the spot loaded and its
  /// reminder scheduled on this device.
  Future<void> startSession({FakeParkingReminderMarkers? withMarkers}) async {
    if (withMarkers != null) {
      withMarkers.markers.addAll(markers.markers);
      markers = withMarkers;
    }
    notifications = ParkingNotifications(
      notifier: notifier,
      markers: markers,
      clock: () => _now,
    )..updateTexts(FakeParkingNotificationTexts());
    parking = ParkingController(
      ownerId: _uid,
      repository: repo,
      location: FakeDeviceLocation(here: _here),
      notifications: notifications,
      clock: () => _now,
    )..start();
    repo.emit(_uid);
    await pumpEventQueue();
    await notifications.idle;
  }

  AccountDeletionController deletion({bool withSession = true}) =>
      AccountDeletionController(
        auth: auth,
        vehicles: vehicles,
        userRecord: _UserRecord(),
        notifications: notifier,
        parking: ParkingAccountCleanup(
          repository: repo,
          markers: markers,
          controller: withSession ? parking : null,
          notifications: withSession ? notifications : null,
        ),
      );

  bool reminderScheduled() =>
      notifier.scheduled.containsKey(ParkingNotification.id);

  setUp(() {
    _log.clear();
    auth = _LoggingAuth();
    vehicles = _LoggingVehicles();
    repo = _LoggingParking();
    notifier = _LoggingNotifier();
    markers = FakeParkingReminderMarkers();
  });

  tearDown(() {
    parking.dispose();
    repo.dispose();
    vehicles.dispose();
    auth.dispose();
    notifier.dispose();
  });

  group('success (FMC-FR-15)', () {
    test(
      'the spot, its reminder and the marker go before the account',
      () async {
        seedWithReminder();
        await startSession();
        expect(reminderScheduled(), isTrue);

        expect(
          await deletion().delete(ownerId: _uid, password: 'secret1'),
          isTrue,
        );
        expect(repo.server[_uid], isNull);
        expect(markers.markers[_uid], isNull);
        expect(reminderScheduled(), isFalse);
        expect(notifier.cancelled, contains(ParkingNotification.id));
        expect(auth.currentUser, isNull);
        expect(_log, [
          'record',
          'vehicle',
          'vehicle',
          'parking',
          'notifications',
          'account',
        ]);
      },
    );

    test(
      'no spot: succeeds (removing a missing spot is not an error)',
      () async {
        await startSession();
        expect(
          await deletion().delete(ownerId: _uid, password: 'secret1'),
          isTrue,
        );
        expect(repo.deleteCalls, 1);
        expect(auth.currentUser, isNull);
      },
    );

    test('without the session (e.g. the screen alone): the spot and the '
        "device's marker are still removed", () async {
      seedWithReminder();
      await startSession();
      expect(
        await deletion(withSession: false)
            .delete(ownerId: _uid, password: 'secret1'),
        isTrue,
      );
      expect(repo.server[_uid], isNull);
      expect(markers.markers[_uid], isNull);
      expect(reminderScheduled(), isFalse, reason: 'cancelAll');
    });

    test('a newer spot saved elsewhere is removed too (no time saved '
        'condition)', () async {
      seedWithReminder();
      await startSession();
      // Another device replaced the spot; this session hasn't seen it.
      repo.server[_uid] = ParkingSpot(
        savedAt: repo.nextSavedAt(),
        note: 'Elsewhere',
      );
      expect(
        await deletion().delete(ownerId: _uid, password: 'secret1'),
        isTrue,
      );
      expect(repo.server[_uid], isNull);
    });
  });

  group('nothing recreated during the deletion', () {
    test('a save already running finishes first and is then deleted', () async {
      await startSession();
      repo.hold = Completer();
      final saving = parking.saveNoteOnly(note: 'Gate 3');
      await pumpEventQueue();
      expect(parking.isBusy, isTrue);

      final deleting = deletion().delete(ownerId: _uid, password: 'secret1');
      await pumpEventQueue();
      expect(_log, isEmpty, reason: 'waits for the running save');
      repo.hold!.complete();
      repo.hold = null;

      expect((await saving).isSaved, isTrue);
      expect(await deleting, isTrue);
      expect(repo.saveCalls, 1);
      expect(repo.server[_uid], isNull);
      expect(markers.markers[_uid], isNull);
    });

    test('no change starts while it runs', () async {
      seedWithReminder();
      await startSession();
      auth.gate = Completer();
      final deleting = deletion().delete(ownerId: _uid, password: 'secret1');
      await pumpEventQueue();
      auth.gate!.complete(); // reauthenticated; now suspended
      await pumpEventQueue();
      expect(parking.isBusy, isTrue);
      expect(
        (await parking.saveNoteOnly(note: 'X')).outcome,
        ParkingOutcome.busy,
      );
      expect((await parking.found()).outcome, ParkingOutcome.busy);
      expect((await parking.edit(note: 'Y')).outcome, ParkingOutcome.busy);
      expect(await deleting, isTrue);
      expect(repo.saveCalls, 0);
      expect(repo.updateCalls, 0);
      expect(repo.deleteCalls, 1, reason: 'only the deletion');
    });

    test('server data arriving during it schedules no reminder', () async {
      final spot = seedWithReminder();
      await startSession();
      final cleanup = ParkingAccountCleanup(
        repository: repo,
        markers: markers,
        controller: parking,
        notifications: notifications,
      );
      await cleanup.suspend();
      await notifier.cancel(ParkingNotification.id);
      repo.emit(_uid);
      await notifications.sync(_uid, spot);
      await notifications.idle;
      expect(reminderScheduled(), isFalse);
    });
  });

  group('failures are never success; the session works again', () {
    test('a wrong password: nothing deleted, nothing suspended', () async {
      seedWithReminder();
      await startSession();
      final c = deletion();
      expect(await c.delete(ownerId: _uid, password: 'wrong'), isFalse);
      expect(c.failure, AccountDeletionFailure.wrongPassword);
      expect(repo.server[_uid], isNotNull);
      expect(markers.markers[_uid], isNotNull);
      expect(reminderScheduled(), isTrue);
      expect(parking.isBusy, isFalse);
      expect(_log, isEmpty);
    });

    test('the spot cannot be deleted (offline): the account stays, the '
        'reminder and marker stay, and the session resumes', () async {
      seedWithReminder();
      await startSession();
      repo.failNext = DataFailure.network;
      final c = deletion();
      expect(await c.delete(ownerId: _uid, password: 'secret1'), isFalse);
      expect(c.failure, AccountDeletionFailure.network);
      expect(auth.currentUser, isNotNull);
      expect(auth.deleteCalls, 0);
      expect(_log, isNot(contains('account')));
      expect(repo.server[_uid], isNotNull);
      expect(markers.markers[_uid], isNotNull);
      expect(parking.isBusy, isFalse);
      await notifications.idle;
      expect(reminderScheduled(), isTrue, reason: 'kept in step again');
      // Repeating it completes it.
      expect(await c.delete(ownerId: _uid, password: 'secret1'), isTrue);
      expect(repo.server[_uid], isNull);
    });

    test(
      "the device's marker cannot be cleared: not reported as done",
      () async {
        seedWithReminder();
        await startSession(withMarkers: _BrokenMarkers());
        final c = deletion();
        expect(await c.delete(ownerId: _uid, password: 'secret1'), isFalse);
        expect(c.failure, AccountDeletionFailure.failed);
        expect(auth.deleteCalls, 0);
        expect(parking.isBusy, isFalse);
      },
    );

    test('the account itself cannot be deleted: reported, the session '
        'resumes (the spot is already gone)', () async {
      seedWithReminder();
      await startSession();
      auth.deleteFailure = AuthFailure.network;
      final c = deletion();
      expect(await c.delete(ownerId: _uid, password: 'secret1'), isFalse);
      expect(c.failure, AccountDeletionFailure.network);
      expect(auth.currentUser, isNotNull);
      expect(repo.server[_uid], isNull);
      expect(parking.isBusy, isFalse);
      // A new spot can be saved again.
      expect((await parking.saveNoteOnly(note: 'Gate 4')).isSaved, isTrue);
    });
  });

  group('vehicles never take the spot with them (FMC §6.4)', () {
    test('archiving or deleting a vehicle leaves the spot', () async {
      seedWithReminder();
      await startSession();
      await vehicles.archiveVehicle(ownerId: _uid, vehicleId: 'v1');
      await vehicles.deleteVehicle(ownerId: _uid, vehicleId: 'v1');
      await vehicles.deleteVehicle(ownerId: _uid, vehicleId: 'v2');
      await pumpEventQueue();
      expect(repo.deleteCalls, 0);
      expect(repo.server[_uid], isNotNull);
      expect(parking.spot, isNotNull);
      expect(markers.markers[_uid], isNotNull);
      expect(reminderScheduled(), isTrue);
    });
  });
}
