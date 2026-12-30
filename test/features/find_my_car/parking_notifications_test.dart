// Find My Car: the parking reminder notification on this device.
// Traceability: FMC-FR-06/07/12/13/14, FMC-AC-09/11/12/14, FMC-NFR-05.
import 'dart:async';

import 'package:car_care/features/find_my_car/application/parking_notifications.dart';
import 'package:car_care/features/find_my_car/data/local_parking_reminder_markers.dart';
import 'package:car_care/features/find_my_car/domain/parking_notification.dart';
import 'package:car_care/features/find_my_car/domain/parking_spot.dart';
import 'package:car_care/features/reminders/application/reminder_notifier.dart';
import 'package:car_care/features/reminders/domain/reminder_schedule.dart';
import 'package:car_care/shared/location/geo_point.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_notifier.dart';
import '../../helpers/fake_parking.dart';

final DateTime now = DateTime(2026, 12, 29, 17);
final DateTime saved = DateTime(2026, 12, 29, 16, 50);
const String secretNote = 'Level -2, pillar B14';

ParkingSpot spot({
  DateTime? savedAt,
  int endInMinutes = 60,
  int? reminder = 15,
  bool withEnd = true,
}) => ParkingSpot(
  savedAt: savedAt ?? saved,
  location: const GeoPoint(32.0853, 34.7818),
  accuracyMeters: 8,
  note: secretNote,
  endTime: withEnd ? now.add(Duration(minutes: endInMinutes)) : null,
  reminderMinutes: withEnd ? reminder : null,
);

/// A notifier whose scheduling waits (like the plugin preparing the
/// channel), recording the order of the calls.
class _SlowNotifier extends FakeReminderNotifier {
  Completer<void>? gate;
  final List<String> calls = [];

  @override
  Future<bool> schedule({
    required int id,
    required DateTime fireAt,
    required NotificationTexts texts,
    required NotificationChannelTexts channel,
    required bool exact,
    String? payload,
  }) async {
    calls.add('schedule');
    await gate?.future;
    return super.schedule(
      id: id,
      fireAt: fireAt,
      texts: texts,
      channel: channel,
      exact: exact,
      payload: payload,
    );
  }

  @override
  Future<void> cancel(int id) {
    calls.add('cancel');
    return super.cancel(id);
  }

  @override
  Future<void> cancelAll() {
    calls.add('cancelAll');
    return super.cancelAll();
  }
}

/// A notifier whose plugin fails.
class _BrokenNotifier extends FakeReminderNotifier {
  @override
  Future<bool> schedule({
    required int id,
    required DateTime fireAt,
    required NotificationTexts texts,
    required NotificationChannelTexts channel,
    required bool exact,
    String? payload,
  }) => throw StateError('plugin');

  @override
  Future<void> cancel(int id) => throw StateError('plugin');
}

void main() {
  group('ParkingNotification', () {
    test('the reserved id conflicts with no other notification', () {
      const id = ParkingNotification.id;
      // Service reminders: 0 to 2^31-1.
      expect(id, isNegative);
      // Debug test switch (reminders_screen.dart).
      expect([
        -1,
        -301,
        for (var i = 1; i <= 10; i++) ...[-100 - i, -200 - i],
      ], isNot(contains(id)));
      // A 32-bit Android id.
      expect(id, greaterThanOrEqualTo(-0x80000000));
      expect(
        ReminderSchedule.notificationId(
          ownerId: 'alice',
          vehicleId: 'v1',
          reminderId: 'insurance',
          dueDate: DateTime(2027),
          moment: ReminderMoment.values.first,
        ),
        isNonNegative,
      );
    });

    test('the payload names only the account', () {
      final payload = ParkingNotification.payload('alice');
      expect(payload, 'parking/alice');
      expect(ParkingNotification.ownerOf(payload), 'alice');
      expect(
        ParkingNotification.ownerOf(ParkingNotification.payload('a/b c')),
        'a/b c',
      );
      // Not mistaken for a service reminder, and vice versa.
      expect(ReminderPayload.decode(payload), isNull);
      expect(
        ParkingNotification.ownerOf(
          ReminderPayload.encode(
            ownerId: 'alice',
            vehicleId: 'v1',
            reminderId: 'insurance',
          ),
        ),
        isNull,
      );
      for (final bad in [
        null,
        '',
        'parking',
        'parking/',
        'other/alice',
        'parking/a/b',
        'parking/%E0',
      ]) {
        expect(ParkingNotification.ownerOf(bad), isNull, reason: '$bad');
      }
    });
  });

  group('ParkingReminderMarker', () {
    test('only for a spot with a reminder', () {
      expect(ParkingReminderMarker.of(spot(reminder: null)), isNull);
      expect(ParkingReminderMarker.of(spot(withEnd: false)), isNull);
      final marker = ParkingReminderMarker.of(spot())!;
      expect(marker.minutes, 15);
      expect(marker.matches(spot()), isTrue);
    });

    test('matches only the same spot with the same schedule', () {
      final marker = ParkingReminderMarker.of(spot())!;
      expect(marker.isFor(spot(endInMinutes: 90)), isTrue);
      expect(marker.matches(spot(endInMinutes: 90)), isFalse);
      expect(marker.matches(spot(reminder: 30)), isFalse);
      final other = spot(savedAt: saved.add(const Duration(seconds: 1)));
      expect(marker.isFor(other), isFalse);
      expect(marker.matches(other), isFalse);
    });

    test('is stored without the location or the note', () {
      final marker = ParkingReminderMarker.of(spot())!;
      final text = marker.encode();
      expect(text, isNot(contains('32.0853')));
      expect(text, isNot(contains('B14')));
      expect(ParkingReminderMarker.decode(text), marker);
      for (final bad in [null, '', '1|2', 'a|b|c', '1|2|3|4']) {
        expect(ParkingReminderMarker.decode(bad), isNull, reason: '$bad');
      }
    });
  });

  group('LocalParkingReminderMarkers', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('one marker per account, kept on the device', () async {
      const store = LocalParkingReminderMarkers();
      final marker = ParkingReminderMarker.of(spot())!;
      expect(await store.read('alice'), isNull);
      await store.write('alice', marker);
      expect(await store.read('alice'), marker);
      expect(await store.read('bob'), isNull, reason: 'account-scoped');
      await store.clear('alice');
      expect(await store.read('alice'), isNull);
    });

    test('a damaged value is ignored', () async {
      SharedPreferences.setMockInitialValues({
        LocalParkingReminderMarkers.keyOf('alice'): 'broken',
      });
      expect(await const LocalParkingReminderMarkers().read('alice'), isNull);
    });
  });

  group('ParkingNotifications', () {
    late FakeReminderNotifier notifier;
    late FakeParkingReminderMarkers markers;
    late ParkingNotifications notifications;

    setUp(() {
      notifier = FakeReminderNotifier();
      markers = FakeParkingReminderMarkers();
      notifications = ParkingNotifications(
        notifier: notifier,
        markers: markers,
        clock: () => now,
      )..updateTexts(FakeParkingNotificationTexts());
    });

    ScheduledNotification? scheduled() =>
        notifier.scheduled[ParkingNotification.id];

    test(
      'selected here: one notification before the end (FMC-AC-09)',
      () async {
        await notifications.selectedHere('alice', spot());
        final n = scheduled()!;
        expect(n.fireAt, now.add(const Duration(minutes: 45)));
        expect(n.payload, 'parking/alice');
        expect(notifier.scheduled.keys, [ParkingNotification.id]);
        expect(notifier.exactById[ParkingNotification.id], isTrue);
        expect(markers.markers['alice'], ParkingReminderMarker.of(spot()));
      },
    );

    test('closed (sign-out): queued work schedules nothing; the marker '
        'stays for the same account (REM-FR-11, FMC-FR-14)', () async {
      markers.markers['alice'] = ParkingReminderMarker.of(spot())!;
      // Queued before the session ended, run after.
      final pending = notifications.sync('alice', spot());
      notifications.close();
      await pending;
      notifications.updateTexts(FakeParkingNotificationTexts());
      await notifications.sync('alice', spot());
      await notifications.idle;
      expect(notifier.scheduled, isEmpty);
      expect(notifier.scheduleCalls, 0);
      expect(markers.markers['alice'], isNotNull);
    });

    test('sign-out while the plugin is scheduling: cancelled again after '
        'it, so the "cancel all" cannot be undone (REM-FR-11)', () async {
      final slow = _SlowNotifier()..gate = Completer();
      final n = ParkingNotifications(
        notifier: slow,
        markers: markers,
        clock: () => now,
      )..updateTexts(FakeParkingNotificationTexts());
      markers.markers['alice'] = ParkingReminderMarker.of(spot())!;
      final syncing = n.sync('alice', spot());
      await pumpEventQueue();
      expect(slow.calls, ['schedule'], reason: 'inside the plugin call');
      // AuthGate cancels everything, then the shell closes the session.
      await slow.cancelAll();
      n.close();
      slow.gate!.complete();
      await syncing;
      expect(slow.calls, ['schedule', 'cancelAll', 'cancel']);
      expect(slow.scheduled, isEmpty);
    });

    test('paused (account deletion): nothing scheduled; clear still runs; '
        'resumed: the next sync schedules again', () async {
      markers.markers['alice'] = ParkingReminderMarker.of(spot())!;
      notifications.pause();
      await notifications.sync('alice', spot());
      notifications.updateTexts(FakeParkingNotificationTexts());
      await notifications.idle;
      expect(scheduled(), isNull);
      notifications.resume();
      await notifications.sync('alice', spot());
      expect(scheduled(), isNotNull);
      notifications.pause();
      await notifications.clear('alice');
      expect(scheduled(), isNull);
      expect(markers.markers['alice'], isNull);
    });

    test('every option, 5 to 30 minutes', () async {
      for (final minutes in ParkingReminder.options) {
        await notifications.selectedHere('alice', spot(reminder: minutes));
        expect(
          scheduled()!.fireAt,
          now.add(Duration(minutes: 60 - minutes)),
          reason: '$minutes',
        );
      }
      expect(notifier.scheduled.length, 1, reason: 'replaced, never added');
    });

    test('no location or note in the payload or texts (FMC-NFR-05)', () async {
      await notifications.selectedHere('alice', spot());
      final n = scheduled()!;
      for (final text in [n.payload!, n.texts.title, n.texts.body]) {
        expect(text, isNot(contains('B14')));
        expect(text, isNot(contains('32.08')));
        expect(text, isNot(contains('34.78')));
      }
    });

    test('approximate when exact alarms are not allowed', () async {
      notifier.exactAllowed = false;
      await notifications.selectedHere('alice', spot());
      expect(notifier.exactById[ParkingNotification.id], isFalse);
    });

    test('another device that did not select it schedules nothing '
        '(FMC-FR-07)', () async {
      await notifications.sync('alice', spot());
      expect(scheduled(), isNull);
      expect(notifier.scheduleCalls, 0);
    });

    test('a schedule changed on another device cancels it here '
        '(FMC-AC-11)', () async {
      await notifications.selectedHere('alice', spot());
      await notifications.sync('alice', spot(endInMinutes: 90));
      expect(scheduled(), isNull);
      expect(notifier.cancelled, contains(ParkingNotification.id));
    });

    test(
      'changing the reminder here replaces the old one (FMC-AC-11)',
      () async {
        await notifications.selectedHere('alice', spot());
        await notifications.selectedHere('alice', spot(reminder: 5));
        expect(scheduled()!.fireAt, now.add(const Duration(minutes: 55)));
        expect(notifier.scheduled.length, 1);
      },
    );

    test('removing the reminder cancels it and the marker', () async {
      await notifications.selectedHere('alice', spot());
      await notifications.selectedHere('alice', spot(reminder: null));
      expect(scheduled(), isNull);
      expect(markers.markers, isEmpty);
      await notifications.selectedHere('alice', spot());
      await notifications.selectedHere('alice', spot(withEnd: false));
      expect(scheduled(), isNull);
    });

    test('Found cancels it and the marker (FMC-FR-12)', () async {
      await notifications.selectedHere('alice', spot());
      await notifications.sync('alice', null);
      expect(scheduled(), isNull);
      expect(markers.markers, isEmpty);
    });

    test(
      'a replacing spot cancels it and the old marker (FMC-FR-13)',
      () async {
        await notifications.selectedHere('alice', spot());
        await notifications.sync(
          'alice',
          spot(savedAt: saved.add(const Duration(minutes: 1))),
        );
        expect(scheduled(), isNull);
        expect(markers.markers, isEmpty);
      },
    );

    test('a reminder already due is not scheduled (FMC-AC-14)', () async {
      await notifications.selectedHere('alice', spot(endInMinutes: 10));
      expect(scheduled(), isNull);
      await notifications.selectedHere('alice', spot(endInMinutes: -30));
      expect(scheduled(), isNull);
    });

    group('once due (found on Android: a late alarm, then a sync)', () {
      late DateTime current;
      late ParkingNotifications onDevice;

      setUp(() async {
        current = now;
        onDevice = ParkingNotifications(
          notifier: notifier,
          markers: markers,
          clock: () => current,
        )..updateTexts(FakeParkingNotificationTexts());
        await onDevice.selectedHere('alice', spot());
        // The reminder time passes; the system shows the notification.
        current = now.add(const Duration(minutes: 46));
        notifier.cancelled.clear();
      });

      test('the same spot synced again leaves it on screen', () async {
        await onDevice.sync('alice', spot());
        await onDevice.sync('alice', spot());
        expect(notifier.cancelled, isNot(contains(ParkingNotification.id)));
        expect(scheduled(), isNotNull);
        expect(markers.markers['alice'], isNotNull);
      });

      test(
        'saved again with the same schedule (a note edit) leaves it',
        () async {
          await onDevice.selectedHere('alice', spot());
          expect(notifier.cancelled, isNot(contains(ParkingNotification.id)));
          expect(scheduled(), isNotNull);
        },
      );

      test(
        'a new schedule whose reminder is also due removes the old one',
        () async {
          await onDevice.selectedHere('alice', spot(reminder: 30));
          expect(notifier.cancelled, contains(ParkingNotification.id));
          expect(scheduled(), isNull);
        },
      );

      test('changed on another device: removed', () async {
        await onDevice.sync('alice', spot(endInMinutes: 90));
        expect(notifier.cancelled, contains(ParkingNotification.id));
        expect(scheduled(), isNull);
      });

      test('Found: removed with the marker', () async {
        await onDevice.sync('alice', null);
        expect(notifier.cancelled, contains(ParkingNotification.id));
        expect(scheduled(), isNull);
        expect(markers.markers, isEmpty);
      });

      test('replaced by a new spot: removed', () async {
        await onDevice.sync(
          'alice',
          spot(savedAt: saved.add(const Duration(minutes: 1))),
        );
        expect(scheduled(), isNull);
        expect(markers.markers, isEmpty);
      });
    });

    test('notifications not allowed: nothing scheduled, marker kept, '
        'scheduled once allowed (FMC-AC-12)', () async {
      notifier.current = NotificationPermission.denied;
      expect(await notifications.permission(), NotificationPermission.denied);
      await notifications.selectedHere('alice', spot());
      expect(scheduled(), isNull);
      expect(markers.markers['alice'], isNotNull);
      notifier.current = NotificationPermission.granted;
      await notifications.sync('alice', spot());
      expect(scheduled(), isNotNull);
    });

    test('signing in again on this device restores it (FMC-FR-14)', () async {
      await notifications.selectedHere('alice', spot());
      await notifier.cancelAll(); // sign-out
      expect(scheduled(), isNull);
      final again = ParkingNotifications(
        notifier: notifier,
        markers: markers,
        clock: () => now,
      )..updateTexts(FakeParkingNotificationTexts());
      await again.sync('alice', spot());
      expect(scheduled()!.payload, 'parking/alice');
    });

    test('another account on this device gets nothing', () async {
      await notifications.selectedHere('alice', spot());
      await notifier.cancelAll();
      await notifications.sync('bob', spot());
      expect(scheduled(), isNull);
      expect(markers.markers.keys, ['alice']);
    });

    test('restored only while still due', () async {
      await notifications.selectedHere('alice', spot(endInMinutes: 60));
      await notifier.cancelAll();
      final later = ParkingNotifications(
        notifier: notifier,
        markers: markers,
        clock: () => now.add(const Duration(minutes: 50)),
      )..updateTexts(FakeParkingNotificationTexts());
      await later.sync('alice', spot(endInMinutes: 60));
      expect(scheduled(), isNull);
    });

    test('scheduled once the texts are set', () async {
      final noTexts = ParkingNotifications(
        notifier: notifier,
        markers: markers,
        clock: () => now,
      );
      await noTexts.selectedHere('alice', spot());
      expect(scheduled(), isNull);
      noTexts.updateTexts(FakeParkingNotificationTexts());
      await noTexts.idle;
      expect(scheduled(), isNotNull);
    });

    test('clear removes the reminder and the marker', () async {
      await notifications.selectedHere('alice', spot());
      await notifications.clear('alice');
      expect(scheduled(), isNull);
      expect(markers.markers, isEmpty);
    });

    test('service reminders are not touched', () async {
      notifier.scheduled[42] = (
        id: 42,
        fireAt: now,
        texts: (title: 't', body: 'b'),
        payload: null,
      );
      await notifications.selectedHere('alice', spot());
      await notifications.sync('alice', null);
      expect(notifier.scheduled.keys, [42]);
    });

    test('operations run in order', () async {
      final a = notifications.selectedHere('alice', spot());
      final b = notifications.sync('alice', null);
      final c = notifications.selectedHere('alice', spot(reminder: 30));
      await Future.wait([a, b, c]);
      expect(scheduled()!.fireAt, now.add(const Duration(minutes: 30)));
    });

    test('a failing plugin never throws while keeping the reminder in '
        'step; clear (account deletion) reports it', () async {
      final broken = ParkingNotifications(
        notifier: _BrokenNotifier(),
        markers: markers,
        clock: () => now,
      )..updateTexts(FakeParkingNotificationTexts());
      await broken.selectedHere('alice', spot());
      await broken.sync('alice', null);
      await expectLater(broken.clear('alice'), throwsStateError);
      // The queue goes on after the failure.
      await broken.sync('alice', null);
    });
  });
}
