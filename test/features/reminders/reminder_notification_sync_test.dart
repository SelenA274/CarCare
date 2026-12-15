// REM-FR-03/04/07/10: the device's notifications follow the reminders.
import 'package:car_care/features/reminders/application/reminder_notification_sync.dart';
import 'package:car_care/features/reminders/domain/reminder.dart';
import 'package:car_care/features/reminders/domain/reminder_schedule.dart';
import 'package:car_care/features/reminders/presentation/reminder_messages.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_notifier.dart';
import '../../helpers/fake_record_repositories.dart';
import '../../helpers/fake_vehicle_repository.dart';

Reminder _r(
  String id,
  DateTime due, {
  String vehicleId = 'v1',
  ReminderType type = ReminderType.insurance,
  ReminderStatus status = ReminderStatus.active,
}) => Reminder(
  id: id,
  vehicleId: vehicleId,
  type: type,
  dueDate: due,
  status: status,
  sourceId: 'insuranceExpiry',
);

void main() {
  late FakeReminderRepository repo;
  late FakeReminderNotifier notifier;
  late ReminderNotificationSync sync;
  late AppLocalizations en;
  late AppLocalizations he;
  final now = DateTime(2027, 3, 1, 8);

  setUpAll(() async {
    en = await AppLocalizations.delegate.load(const Locale('en'));
    he = await AppLocalizations.delegate.load(const Locale('he'));
  });

  setUp(() {
    repo = FakeReminderRepository();
    notifier = FakeReminderNotifier();
    sync = ReminderNotificationSync(
      reminders: repo,
      notifier: notifier,
      ownerId: 'u1',
      clock: () => now,
      debounce: Duration.zero,
    );
  });
  tearDown(() => sync.dispose());

  Future<void> settle() async {
    await pumpEventQueue();
    await sync.idle;
  }

  final v1 = testVehicle(id: 'v1');

  test('REM-AC-01: the day before and on the day, at 09:00, with texts and '
      'a payload', () async {
    repo.seed('u1', _r('insurance', DateTime(2027, 3, 31)));
    sync
      ..updateTexts(LocalizedReminderNotificationTexts(en))
      ..updateVehicles([v1]);
    await settle();
    final n = notifier.scheduled.values.toList()
      ..sort((a, b) => a.fireAt.compareTo(b.fireAt));
    expect(
      [for (final x in n) x.fireAt],
      [DateTime(2027, 3, 30, 9), DateTime(2027, 3, 31, 9)],
    );
    expect(n.first.texts.title, en.notificationInsuranceTomorrow);
    expect(n.last.texts.title, en.notificationInsuranceToday);
    expect(n.first.texts.body, contains('Toyota Corolla'));
    expect(n.first.texts.body, isNot(contains('12-345-67')), reason: 'NFR-05');
    expect(ReminderPayload.decode(n.first.payload), (
      ownerId: 'u1',
      vehicleId: 'v1',
      reminderId: 'insurance',
    ));
  });

  group('exact alarms (G5)', () {
    Future<void> start() async {
      repo
        ..seed('u1', _r('insurance', DateTime(2027, 3, 31)))
        ..seed('u1', _r('license', DateTime(2027, 4, 30)));
      sync
        ..updateTexts(LocalizedReminderNotificationTexts(en))
        ..updateVehicles([v1]);
      await settle();
    }

    test('scheduled exactly when allowed', () async {
      await start();
      expect(notifier.exactById.values, [true, true, true, true]);
    });

    test('approximately when not allowed (fallback)', () async {
      notifier.exactAllowed = false;
      await start();
      expect(notifier.scheduled, hasLength(4));
      expect(notifier.exactById.values, everyElement(isFalse));
    });

    test('granted later: every notification again, exact, same ids, no '
        'duplicates', () async {
      notifier.exactAllowed = false;
      await start();
      final ids = notifier.scheduled.keys.toSet();
      notifier.exactAllowed = true;
      sync.refresh(); // back from the settings screen
      await settle();
      expect(notifier.scheduled.keys.toSet(), ids);
      expect(notifier.exactById.values, everyElement(isTrue));
      expect(notifier.scheduleCalls, 8);
    });

    test('revoked: every notification again, approximate', () async {
      await start();
      notifier.exactAllowed = false;
      sync.refresh();
      await settle();
      expect(notifier.scheduled, hasLength(4));
      expect(notifier.exactById.values, everyElement(isFalse));
      sync.refresh();
      await settle();
      expect(notifier.scheduleCalls, 8, reason: 'nothing more to change');
    });
  });

  test('waits for the texts and the vehicles', () async {
    repo.seed('u1', _r('insurance', DateTime(2027, 3, 31)));
    sync.updateVehicles([v1]);
    await settle();
    expect(notifier.scheduled, isEmpty);
    sync.updateTexts(LocalizedReminderNotificationTexts(en));
    await settle();
    expect(notifier.scheduled, hasLength(2));
  });

  test(
    'REM-AC-02: a new date replaces the notifications, no duplicates',
    () async {
      repo.seed('u1', _r('insurance', DateTime(2027, 3, 31)));
      sync
        ..updateTexts(LocalizedReminderNotificationTexts(en))
        ..updateVehicles([v1]);
      await settle();
      final old = notifier.scheduled.keys.toSet();
      for (final date in [DateTime(2027, 4, 30), DateTime(2027, 5, 31)]) {
        repo.seed('u1', _r('insurance', date));
        await settle();
      }
      expect(notifier.scheduled, hasLength(2));
      expect(notifier.scheduled.keys.toSet().intersection(old), isEmpty);
      expect(
        {for (final n in notifier.scheduled.values) n.fireAt},
        {DateTime(2027, 5, 30, 9), DateTime(2027, 5, 31, 9)},
      );
    },
  );

  test('turning off or completing cancels; unchanged reminders are not '
      'scheduled again', () async {
    repo
      ..seed('u1', _r('insurance', DateTime(2027, 3, 31)))
      ..seed('u1', _r('license', DateTime(2027, 6, 30)));
    sync
      ..updateTexts(LocalizedReminderNotificationTexts(en))
      ..updateVehicles([v1]);
    await settle();
    expect(notifier.scheduled, hasLength(4));
    final calls = notifier.scheduleCalls;
    await repo.setEnabled(
      ownerId: 'u1',
      vehicleId: 'v1',
      reminderId: 'insurance',
      enabled: false,
    );
    await settle();
    expect(notifier.scheduled, hasLength(2));
    expect(notifier.scheduleCalls, calls, reason: 'nothing rescheduled');
    await repo.complete(ownerId: 'u1', vehicleId: 'v1', reminderId: 'license');
    await settle();
    expect(notifier.scheduled, isEmpty);
  });

  test('REM-AC-05: an overdue reminder gets no notification', () async {
    repo.seed('u1', _r('insurance', DateTime(2027, 2, 1)));
    sync
      ..updateTexts(LocalizedReminderNotificationTexts(en))
      ..updateVehicles([v1]);
    await settle();
    expect(notifier.scheduled, isEmpty);
  });

  test('REM-AC-06: an archived vehicle loses its notifications', () async {
    final v2 = testVehicle(id: 'v2', make: 'Mazda', model: '3');
    repo
      ..seed('u1', _r('insurance', DateTime(2027, 3, 31)))
      ..seed('u1', _r('insurance', DateTime(2027, 4, 30), vehicleId: 'v2'));
    sync
      ..updateTexts(LocalizedReminderNotificationTexts(en))
      ..updateVehicles([v1, v2]);
    await settle();
    expect(notifier.scheduled, hasLength(4));
    sync.updateVehicles([
      v1,
      testVehicle(id: 'v2', status: VehicleStatus.archived),
    ]);
    await settle();
    expect(notifier.scheduled, hasLength(2));
    expect(
      notifier.scheduled.values.every(
        (n) => ReminderPayload.decode(n.payload)!.vehicleId == 'v1',
      ),
      isTrue,
    );
  });

  test('a language change rewrites the texts', () async {
    repo.seed('u1', _r('insurance', DateTime(2027, 3, 31)));
    sync
      ..updateTexts(LocalizedReminderNotificationTexts(en))
      ..updateVehicles([v1]);
    await settle();
    sync.updateTexts(LocalizedReminderNotificationTexts(he));
    await settle();
    expect(
      {for (final n in notifier.scheduled.values) n.texts.title},
      {he.notificationInsuranceTomorrow, he.notificationInsuranceToday},
    );
  });

  test('a loading failure never cancels notifications', () async {
    repo.seed('u1', _r('insurance', DateTime(2027, 3, 31)));
    notifier.scheduled[123] = (
      id: 123,
      fireAt: DateTime(2027),
      texts: (title: 't', body: 'b'),
      payload: null,
    );
    repo.watchFailure = DataFailure.network;
    sync
      ..updateTexts(LocalizedReminderNotificationTexts(en))
      ..updateVehicles([v1]);
    await settle();
    expect(notifier.scheduled.keys, [123]);
  });

  test('test notifications (negative ids, D9) are left alone', () async {
    notifier.scheduled[-101] = (
      id: -101,
      fireAt: DateTime(2027),
      texts: (title: 't', body: 'b'),
      payload: null,
    );
    sync
      ..updateTexts(LocalizedReminderNotificationTexts(en))
      ..updateVehicles([v1]);
    await settle();
    expect(notifier.scheduled.keys, [-101]);
  });

  test('next-service texts in Hebrew', () {
    final texts = LocalizedReminderNotificationTexts(he);
    final n = ReminderSchedule.plan([
      (
        ownerId: 'u1',
        reminder: _r(
          'nextService_m1',
          DateTime(2027, 5, 1),
          type: ReminderType.nextService,
        ),
        vehicleIsActive: true,
      ),
    ], now: now);
    expect(texts.of(n.first, v1).title, he.notificationServiceTomorrow);
    expect(texts.of(n.last, v1).title, he.notificationServiceToday);
    expect(texts.channel.name, he.notificationChannelName);
  });
}
