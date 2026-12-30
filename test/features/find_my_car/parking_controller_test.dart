// Find My Car: ParkingController with the reminder on this device.
// Traceability: FMC-FR-02 to FR-08, FR-11 to FR-14, FMC-AC-01 to 07,
// 09 to 14, 18 to 24, FMC-NFR-06, NFR-09 (double tap).
import 'dart:async';

import 'package:car_care/features/find_my_car/application/parking_controller.dart';
import 'package:car_care/features/find_my_car/application/parking_notifications.dart';
import 'package:car_care/features/find_my_car/domain/parking_notification.dart';
import 'package:car_care/features/find_my_car/domain/parking_spot.dart';
import 'package:car_care/features/find_my_car/domain/parking_validators.dart';
import 'package:car_care/features/reminders/application/reminder_notifier.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/location/device_location.dart';
import 'package:car_care/shared/location/geo_point.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_garage_finder.dart';
import '../../helpers/fake_notifier.dart';
import '../../helpers/fake_parking.dart';

final DateTime now = DateTime(2026, 12, 29, 17);
DateTime inMinutes(int minutes) => now.add(Duration(minutes: minutes));
const GeoPoint here = GeoPoint(32.0853, 34.7818);
const Duration readLimit = Duration(milliseconds: 30);

void main() {
  late FakeParkingRepository repo;
  late FakeDeviceLocation location;
  late FakeReminderNotifier notifier;
  late FakeParkingReminderMarkers markers;
  late ParkingNotifications notifications;
  late ParkingController c;

  ParkingController controller({
    String ownerId = 'alice',
    bool withNotifications = true,
  }) => ParkingController(
    ownerId: ownerId,
    repository: repo,
    location: location,
    notifications: withNotifications ? notifications : null,
    clock: () => now,
    locationTimeout: readLimit,
  );

  Future<void> settle() async {
    for (var i = 0; i < 3; i++) {
      await Future<void>.delayed(Duration.zero);
      await notifications.idle;
    }
  }

  /// Starts [c] and lets the server answer with what it holds.
  Future<void> startLive([String ownerId = 'alice']) async {
    c.start();
    repo.emit(ownerId);
    await settle();
  }

  ScheduledNotification? parkingNotification() =>
      notifier.scheduled[ParkingNotification.id];

  /// A spot on the "server", as saved on some device.
  ParkingSpot seed({
    String ownerId = 'alice',
    String? note = 'B14',
    DateTime? endTime,
    int? reminder,
    bool withLocation = true,
  }) => repo.server[ownerId] = ParkingSpot(
    savedAt: repo.nextSavedAt(),
    location: withLocation ? here : null,
    accuracyMeters: withLocation ? 8 : null,
    note: note,
    endTime: endTime,
    reminderMinutes: reminder,
  );

  setUp(() {
    repo = FakeParkingRepository();
    location = FakeDeviceLocation(here: here);
    notifier = FakeReminderNotifier();
    markers = FakeParkingReminderMarkers();
    notifications = ParkingNotifications(
      notifier: notifier,
      markers: markers,
      clock: () => now,
    )..updateTexts(FakeParkingNotificationTexts());
    c = controller();
  });

  tearDown(() async {
    c.dispose();
    await repo.dispose();
  });

  group('location (FMC-FR-02 to FR-04)', () {
    test('allowed: a precise reading with its accuracy', () async {
      location.accuracyMeters = 12;
      await c.locate();
      expect(c.phase, ParkingLocationPhase.located);
      expect(c.fix!.point, here);
      expect(c.fix!.accuracyMeters, 12);
      expect(c.isApproximate, isFalse);
      expect(location.preciseReads, 1);
    });

    test('worse than 50 m is approximate (FMC-FR-03, AC-04)', () async {
      location.accuracyMeters = 50;
      await c.locate();
      expect(c.isApproximate, isFalse);
      location.accuracyMeters = 50.5;
      await c.locate();
      expect(c.isApproximate, isTrue);
      location.accuracyMeters = null;
      await c.locate();
      expect(c.isApproximate, isFalse, reason: 'D5');
    });

    test('not allowed yet: explain, then the system asks', () async {
      location.accessNow = LocationAccess.denied;
      await c.locate();
      expect(c.phase, ParkingLocationPhase.explain);
      expect(location.preciseReads, 0);
      await c.allowLocation();
      expect(location.requests, 1);
      expect(c.phase, ParkingLocationPhase.located);
    });

    test(
      'declined: blocked, with settings and note only (FMC-AC-05)',
      () async {
        location
          ..accessNow = LocationAccess.denied
          ..afterRequest = LocationAccess.denied;
        await c.locate();
        await c.allowLocation();
        expect(c.phase, ParkingLocationPhase.blocked);
        location.accessNow = LocationAccess.deniedForever;
        await c.locate();
        expect(c.phase, ParkingLocationPhase.blocked);
        await c.openLocationSettings();
        expect(location.openedSettings, [LocationAccess.deniedForever]);
      },
    );

    test('location off on the device', () async {
      location.accessNow = LocationAccess.servicesOff;
      await c.locate();
      expect(c.phase, ParkingLocationPhase.servicesOff);
      expect(c.isLocationOff, isTrue);
      await c.openLocationSettings();
      expect(location.openedSettings, [LocationAccess.servicesOff]);
    });

    test('back from the settings with access: reads again', () async {
      location.accessNow = LocationAccess.servicesOff;
      await c.locate();
      location.accessNow = LocationAccess.granted;
      await c.onResumed();
      expect(c.phase, ParkingLocationPhase.located);
    });

    test('no location within the limit: retry (FMC-AC-07)', () async {
      location.here = null;
      await c.locate();
      expect(c.phase, ParkingLocationPhase.timedOut);
      expect(c.fix, isNull);
      location.here = here;
      await c.locate();
      expect(c.phase, ParkingLocationPhase.located);
    });

    test('the default limit is the PRD 15 s', () {
      final defaults = ParkingController(
        ownerId: 'alice',
        repository: repo,
        location: location,
      );
      expect(defaults.locationTimeout, const Duration(seconds: 15));
      defaults.dispose();
    });

    test('a second tap while reading is ignored', () async {
      final first = c.locate();
      final second = c.locate();
      await Future.wait([first, second]);
      expect(location.preciseReads, 1);
    });

    test('leaving forgets the location; a late reading is ignored', () async {
      location.here = null;
      final reading = c.locate();
      await Future<void>.delayed(Duration.zero);
      c.resetLocation();
      location.here = here;
      await reading;
      expect(c.phase, ParkingLocationPhase.idle);
      expect(c.fix, isNull);
    });
  });

  group('saving (FMC-FR-02)', () {
    setUp(startLive);

    test(
      'saved only after the server confirmed; shown from the server',
      () async {
        repo.autoEmit = false;
        await c.locate();
        final result = await c.saveHere(note: '  B14 ');
        expect(result.outcome, ParkingOutcome.saved);
        expect(repo.saveCalls, 1);
        expect(c.spot, isNull, reason: 'not set locally');
        repo.emit('alice');
        await settle();
        expect(c.spot!.location, here);
        expect(c.spot!.note, 'B14');
        expect(c.spot!.savedAt, repo.server['alice']!.savedAt);
      },
    );

    test('saving needs a location read first', () {
      expect(() => c.saveHere(), throwsStateError);
    });

    test('note only needs a note (FMC-AC-06)', () async {
      final empty = await c.saveNoteOnly(note: '   ');
      expect(empty.outcome, ParkingOutcome.invalid);
      expect(empty.errors, [ParkingFieldError.noteRequired]);
      expect(repo.saveCalls, 0);
      final ok = await c.saveNoteOnly(note: 'Level -2');
      expect(ok.isSaved, isTrue);
      expect(c.spot!.hasLocation, isFalse);
    });

    test('invalid input is not sent (FMC-AC-08, AC-10)', () async {
      await c.locate();
      expect((await c.saveHere(note: 'a' * 101)).errors, [
        ParkingFieldError.noteTooLong,
      ]);
      expect((await c.saveHere(endTime: inMinutes(-10))).errors, [
        ParkingFieldError.endTimeInPast,
      ]);
      expect(
        (await c.saveHere(endTime: inMinutes(10), reminderMinutes: 15)).errors,
        [ParkingFieldError.reminderPassed],
      );
      expect(repo.saveCalls, 0);
    });

    test('a double tap saves once (FMC-FR-02, AC-03)', () async {
      await c.locate();
      repo.hold = Completer<void>();
      final first = c.saveHere();
      final second = await c.saveHere();
      expect(second.outcome, ParkingOutcome.busy);
      expect(c.isBusy, isTrue);
      expect((await c.edit(note: 'x')).outcome, ParkingOutcome.busy);
      expect((await c.found()).outcome, ParkingOutcome.busy);
      expect((await c.retry()).outcome, ParkingOutcome.busy);
      expect((await c.saveNoteOnly(note: 'x')).outcome, ParkingOutcome.busy);
      repo.hold!.complete();
      expect((await first).isSaved, isTrue);
      expect(c.isBusy, isFalse);
      expect(repo.saveCalls, 1);
    });

    test('a reminder is scheduled here once the server shows the spot '
        '(FMC-AC-09)', () async {
      await c.locate();
      final result = await c.saveHere(
        endTime: inMinutes(60),
        reminderMinutes: 15,
      );
      await settle();
      expect(result.reminder, ParkingReminderDelivery.scheduled);
      expect(parkingNotification()!.fireAt, inMinutes(45));
      expect(parkingNotification()!.payload, 'parking/alice');
      expect(markers.markers['alice']!.savedAt, c.spot!.savedAt);
    });

    test('notifications not allowed: the end time is saved, the user is '
        'told (FMC-AC-12)', () async {
      notifier.current = NotificationPermission.denied;
      await c.locate();
      final result = await c.saveHere(
        endTime: inMinutes(60),
        reminderMinutes: 15,
      );
      await settle();
      expect(result.isSaved, isTrue);
      expect(result.reminder, ParkingReminderDelivery.notAllowed);
      expect(repo.server['alice']!.endTime, inMinutes(60));
      expect(parkingNotification(), isNull);
    });

    test('without notifications on the device', () async {
      final bare = controller(withNotifications: false);
      bare.start();
      await bare.locate();
      final result = await bare.saveHere(
        endTime: inMinutes(60),
        reminderMinutes: 15,
      );
      expect(result.reminder, ParkingReminderDelivery.unavailable);
      bare.dispose();
    });

    test('no reminder chosen: nothing to report', () async {
      await c.locate();
      expect((await c.saveHere()).reminder, ParkingReminderDelivery.none);
    });
  });

  group('failures (FMC-FR-11)', () {
    setUp(startLive);

    test(
      'offline: not saved, input kept, nothing scheduled (FMC-AC-18)',
      () async {
        await c.locate();
        repo.failNext = DataFailure.network;
        final result = await c.saveHere(
          note: 'B14',
          endTime: inMinutes(60),
          reminderMinutes: 15,
        );
        await settle();
        expect(result.outcome, ParkingOutcome.failed);
        expect(result.failure, DataFailure.network);
        expect(c.failedInput!.note, 'B14');
        expect(c.failedInput!.endTime, inMinutes(60));
        expect(c.failedInput!.location, here);
        expect(c.hasUncertainChange, isTrue);
        expect(c.spot, isNull);
        expect(parkingNotification(), isNull);
        expect(markers.markers, isEmpty);
      },
    );

    test('rejected by the server: not uncertain', () async {
      repo.failNext = DataFailure.permissionDenied;
      final result = await c.saveNoteOnly(note: 'B14');
      expect(result.failure, DataFailure.permissionDenied);
      expect(c.hasUncertainChange, isFalse);
      expect(c.failedInput!.note, 'B14');
    });

    test('retry sends the same input again', () async {
      repo.failNext = DataFailure.network;
      await c.saveNoteOnly(note: 'B14', endTime: inMinutes(60));
      final result = await c.retry();
      await settle();
      expect(result.isSaved, isTrue);
      expect(repo.saveCalls, 2);
      expect(c.spot!.note, 'B14');
      expect(c.failedInput, isNull);
      expect(c.hasUncertainChange, isFalse);
    });

    test('a late commit is confirmed by the server, never re-sent', () async {
      await c.locate();
      repo
        ..failNext = DataFailure.network
        ..applyDespiteFailure = true;
      final result = await c.saveHere(
        note: 'B14',
        endTime: inMinutes(60),
        reminderMinutes: 15,
      );
      expect(
        result.outcome,
        ParkingOutcome.failed,
        reason:
            'no success '
            'without the server',
      );
      expect(parkingNotification(), isNull);
      repo.emit('alice'); // the server's data shows it after all
      await settle();
      expect(c.confirmedLate, ParkingChange.save);
      expect(c.failedInput, isNull);
      expect(c.hasUncertainChange, isFalse);
      expect(
        parkingNotification()!.fireAt,
        inMinutes(45),
        reason: 'chosen on this device',
      );
      expect((await c.retry()).isSaved, isTrue);
      expect(repo.saveCalls, 1, reason: 'not sent again');
      c.acknowledgeLate();
      expect(c.confirmedLate, isNull);
    });

    test('a retry checks the server first', () async {
      repo
        ..failNext = DataFailure.network
        ..hold = Completer<void>();
      final saving = c.saveNoteOnly(note: 'B14');
      await settle();
      // The commit reaches the server, which shows it while the save is
      // still waiting for its (lost) answer.
      seed(withLocation: false, note: 'B14');
      repo.emit('alice');
      await settle();
      repo.hold!.complete();
      expect((await saving).outcome, ParkingOutcome.failed);
      expect(c.hasUncertainChange, isTrue);
      final result = await c.retry();
      expect(result.isSaved, isTrue);
      expect(repo.saveCalls, 1, reason: 'not sent again');
      expect(c.hasUncertainChange, isFalse);
      expect(c.failedInput, isNull);
    });

    test(
      'the live spot cannot load: reported, reminder untouched, retry',
      () async {
        seed(endTime: inMinutes(60), reminder: 15);
        repo.emit('alice');
        await settle();
        await notifications.selectedHere('alice', repo.server['alice']!);
        repo.emitError(DataFailure.network);
        await settle();
        expect(c.loadFailure, DataFailure.network);
        expect(c.isLive, isFalse);
        expect(parkingNotification(), isNotNull);
        c.retryLoad();
        expect(repo.watchCalls, 2);
        repo.emit('alice');
        await settle();
        expect(c.isLive, isTrue);
        expect(c.loadFailure, isNull);
      },
    );

    test('Found without the server\'s data is not reported as done', () async {
      final offline = controller();
      offline.start();
      repo.emitError(DataFailure.network);
      await settle();
      expect((await offline.found()).failure, DataFailure.network);
      expect(repo.deleteCalls, 0);
      offline.dispose();
    });
  });

  group('replacing (FMC-FR-13)', () {
    test('the new spot replaces the old one and its reminder', () async {
      seed(endTime: inMinutes(60), reminder: 15);
      await startLive();
      await notifications.selectedHere('alice', c.spot!);
      expect(parkingNotification(), isNotNull);
      final old = c.spot!;
      final result = await c.saveNoteOnly(note: 'New place');
      await settle();
      expect(result.isSaved, isTrue);
      expect(c.spot!.savedAt, isNot(old.savedAt));
      expect(c.spot!.note, 'New place');
      expect(parkingNotification(), isNull);
      expect(markers.markers, isEmpty);
    });

    test('a failed replacement keeps the old spot and reminder', () async {
      seed(endTime: inMinutes(60), reminder: 15);
      await startLive();
      await notifications.selectedHere('alice', c.spot!);
      final old = c.spot!;
      repo.failNext = DataFailure.network;
      expect((await c.saveNoteOnly(note: 'New')).isSaved, isFalse);
      await settle();
      expect(c.spot, old);
      expect(repo.server['alice'], old);
      expect(parkingNotification(), isNotNull);
    });

    test('a replacement with a reminder moves it to the new spot', () async {
      seed(endTime: inMinutes(60), reminder: 15);
      await startLive();
      await notifications.selectedHere('alice', c.spot!);
      await c.saveNoteOnly(
        note: 'New',
        endTime: inMinutes(90),
        reminderMinutes: 30,
      );
      await settle();
      expect(parkingNotification()!.fireAt, inMinutes(60));
      expect(markers.markers['alice']!.savedAt, c.spot!.savedAt);
    });
  });

  group('editing (FMC-FR-05 to FR-07)', () {
    test('the note only: the reminder stays where it was chosen', () async {
      seed(endTime: inMinutes(60), reminder: 15);
      await startLive();
      final result = await c.edit(
        note: 'C3',
        endTime: c.spot!.endTime,
        reminderMinutes: 15,
      );
      await settle();
      expect(result.isSaved, isTrue);
      expect(result.reminder, ParkingReminderDelivery.none);
      expect(repo.server['alice']!.note, 'C3');
      expect(parkingNotification(), isNull, reason: 'chosen elsewhere');
      expect(markers.markers, isEmpty);
    });

    test('a new end time and reminder move it here and replace the old '
        'one (FMC-AC-11)', () async {
      seed(endTime: inMinutes(60), reminder: 15);
      await startLive();
      await notifications.selectedHere('alice', c.spot!);
      final result = await c.edit(
        note: 'B14',
        endTime: inMinutes(120),
        reminderMinutes: 10,
      );
      await settle();
      expect(result.reminder, ParkingReminderDelivery.scheduled);
      expect(parkingNotification()!.fireAt, inMinutes(110));
      expect(notifier.scheduled.length, 1);
      expect(c.spot!.savedAt, repo.server['alice']!.savedAt);
    });

    test('removing the end time cancels the reminder', () async {
      seed(endTime: inMinutes(60), reminder: 15);
      await startLive();
      await notifications.selectedHere('alice', c.spot!);
      await c.edit(note: 'B14');
      await settle();
      expect(repo.server['alice']!.endTime, isNull);
      expect(parkingNotification(), isNull);
      expect(markers.markers, isEmpty);
    });

    test(
      'notifications not allowed: the end time is saved (FMC-AC-12)',
      () async {
        seed();
        await startLive();
        notifier.current = NotificationPermission.denied;
        final result = await c.edit(
          note: 'B14',
          endTime: inMinutes(60),
          reminderMinutes: 15,
        );
        expect(result.reminder, ParkingReminderDelivery.notAllowed);
        expect(repo.server['alice']!.reminderMinutes, 15);
      },
    );

    test('a spot whose time ended can still change its note (D3)', () async {
      seed(endTime: inMinutes(-60), reminder: 15);
      await startLive();
      final result = await c.edit(
        note: 'C3',
        endTime: c.spot!.endTime,
        reminderMinutes: 15,
      );
      expect(result.isSaved, isTrue);
      expect(
        (await c.edit(
          note: 'C3',
          endTime: inMinutes(-30),
          reminderMinutes: null,
        )).errors,
        [ParkingFieldError.endTimeInPast],
      );
    });

    test('a note-only spot keeps a note', () async {
      seed(withLocation: false);
      await startLive();
      expect((await c.edit(note: '')).errors, [ParkingFieldError.noteRequired]);
      expect(repo.updateCalls, 0);
    });

    test('no change: nothing sent', () async {
      seed(note: 'B14');
      await startLive();
      expect((await c.edit(note: 'B14')).isSaved, isTrue);
      expect(repo.updateCalls, 0);
    });

    test('offline: not saved, input kept', () async {
      seed(note: 'B14');
      await startLive();
      repo.failNext = DataFailure.network;
      final result = await c.edit(note: 'C3', endTime: inMinutes(60));
      expect(result.failure, DataFailure.network);
      expect(c.failedInput!.note, 'C3');
      expect(repo.server['alice']!.note, 'B14');
    });

    test('a late edit is confirmed by the server', () async {
      seed(note: 'B14');
      await startLive();
      repo
        ..failNext = DataFailure.network
        ..applyDespiteFailure = true;
      await c.edit(note: 'C3', endTime: inMinutes(60), reminderMinutes: 15);
      expect(parkingNotification(), isNull);
      repo.emit('alice');
      await settle();
      expect(c.confirmedLate, ParkingChange.edit);
      expect(parkingNotification()!.fireAt, inMinutes(45));
      expect((await c.retry()).isSaved, isTrue);
      expect(repo.updateCalls, 1);
    });

    test('replaced or found on another device: not found', () async {
      seed();
      await startLive();
      seed(note: 'Other device'); // replaced, not yet shown here
      expect((await c.edit(note: 'C3')).failure, DataFailure.notFound);
      expect(repo.server['alice']!.note, 'Other device');
    });

    test('nothing to edit', () async {
      await startLive();
      expect((await c.edit(note: 'C3')).failure, DataFailure.notFound);
    });
  });

  group('Found (FMC-FR-12)', () {
    test('removes the spot and its reminder', () async {
      seed(endTime: inMinutes(60), reminder: 15);
      await startLive();
      await notifications.selectedHere('alice', c.spot!);
      final result = await c.found();
      await settle();
      expect(result.isSaved, isTrue);
      expect(repo.server['alice'], isNull);
      expect(c.spot, isNull);
      expect(parkingNotification(), isNull);
      expect(markers.markers, isEmpty);
    });

    test('offline: kept, reminder kept, retry', () async {
      seed(endTime: inMinutes(60), reminder: 15);
      await startLive();
      await notifications.selectedHere('alice', c.spot!);
      repo.failNext = DataFailure.network;
      expect((await c.found()).failure, DataFailure.network);
      await settle();
      expect(c.spot, isNotNull);
      expect(parkingNotification(), isNotNull);
      expect((await c.retry()).isSaved, isTrue);
      await settle();
      expect(parkingNotification(), isNull);
    });

    test('a newer spot from another device is kept', () async {
      seed();
      await startLive();
      seed(note: 'Newer');
      expect((await c.found()).failure, DataFailure.notFound);
      expect(repo.server['alice']!.note, 'Newer');
    });
  });

  group('same device only (FMC-FR-07, FR-14)', () {
    test('a reminder set on another device is not scheduled here', () async {
      seed(endTime: inMinutes(60), reminder: 15);
      await startLive();
      expect(parkingNotification(), isNull);
      expect(notifier.scheduleCalls, 0);
    });

    test('changed on another device: cancelled here', () async {
      seed(endTime: inMinutes(60), reminder: 15);
      await startLive();
      await notifications.selectedHere('alice', c.spot!);
      final current = repo.server['alice']!;
      repo.server['alice'] = current.copyWith(
        endTime: inMinutes(90),
        reminderMinutes: 30,
      );
      repo.emit('alice');
      await settle();
      expect(parkingNotification(), isNull);
    });

    test('found on another device: cancelled here', () async {
      seed(endTime: inMinutes(60), reminder: 15);
      await startLive();
      await notifications.selectedHere('alice', c.spot!);
      repo.server['alice'] = null;
      repo.emit('alice');
      await settle();
      expect(parkingNotification(), isNull);
      expect(markers.markers, isEmpty);
    });

    test('signing out and in again restores it on this device', () async {
      await startLive();
      await c.locate();
      await c.saveHere(endTime: inMinutes(60), reminderMinutes: 15);
      await settle();
      expect(parkingNotification(), isNotNull);
      // Sign-out: AuthGate cancels every notification.
      c.dispose();
      await notifier.cancelAll();
      expect(parkingNotification(), isNull);
      // The same account signs in again.
      c = controller();
      await startLive();
      expect(parkingNotification()!.fireAt, inMinutes(45));
    });

    test('another account signing in on this device gets nothing', () async {
      await startLive();
      await c.locate();
      await c.saveHere(endTime: inMinutes(60), reminderMinutes: 15);
      await settle();
      c.dispose();
      await notifier.cancelAll();
      repo.server['bob'] = repo.server['alice'];
      c = controller(ownerId: 'bob');
      await startLive('bob');
      expect(parkingNotification(), isNull);
    });
  });
}
