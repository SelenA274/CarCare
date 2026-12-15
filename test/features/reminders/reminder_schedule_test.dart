import 'package:car_care/features/reminders/domain/reminder.dart';
import 'package:car_care/features/reminders/domain/reminder_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

Reminder _r(
  String id,
  DateTime due, {
  ReminderStatus status = ReminderStatus.active,
}) => Reminder(
  id: id,
  vehicleId: 'v1',
  type: ReminderType.insurance,
  dueDate: due,
  status: status,
  sourceId: 'insuranceExpiry',
);

ReminderOfVehicle _of(Reminder r, {bool active = true}) =>
    (ownerId: 'alice', reminder: r, vehicleIsActive: active);

void main() {
  final now = DateTime(2027, 3, 1, 8);

  test('REM-FR-03: 09:00 the day before and on the day', () {
    final plan = ReminderSchedule.plan([
      _of(_r('insurance', DateTime(2027, 3, 31))),
    ], now: now);
    expect(
      [for (final n in plan) n.fireAt],
      [DateTime(2027, 3, 30, 9), DateTime(2027, 3, 31, 9)],
    );
    expect(
      [for (final n in plan) n.moment],
      [ReminderMoment.dayBefore, ReminderMoment.onDay],
    );
    expect(plan.first.type, ReminderType.insurance);
    expect(plan.first.dueDate, DateTime(2027, 3, 31));
  });

  test('the day before crosses months and leap years', () {
    expect(
      ReminderSchedule.fireTime(DateTime(2028, 3, 1), ReminderMoment.dayBefore),
      DateTime(2028, 2, 29, 9),
    );
    expect(
      ReminderSchedule.fireTime(DateTime(2027, 1, 1), ReminderMoment.dayBefore),
      DateTime(2026, 12, 31, 9),
    );
  });

  test('times that have passed are left out (REM-FR-07)', () {
    // Due today, before 09:00: only the on-day one.
    var plan = ReminderSchedule.plan([
      _of(_r('a', DateTime(2027, 3, 1))),
    ], now: now);
    expect([for (final n in plan) n.moment], [ReminderMoment.onDay]);
    // Exactly 09:00 counts as passed.
    plan = ReminderSchedule.plan([
      _of(_r('a', DateTime(2027, 3, 1))),
    ], now: DateTime(2027, 3, 1, 9));
    expect(plan, isEmpty);
    // Overdue.
    expect(
      ReminderSchedule.plan([_of(_r('a', DateTime(2027, 2, 1)))], now: now),
      isEmpty,
    );
  });

  test('nothing for done, turned-off reminders or inactive vehicles '
      '(REM-FR-10)', () {
    final due = DateTime(2027, 5, 1);
    expect(
      ReminderSchedule.plan([
        _of(_r('a', due, status: ReminderStatus.completed)),
        _of(_r('b', due, status: ReminderStatus.cancelled)),
        _of(_r('c', due), active: false),
      ], now: now),
      isEmpty,
    );
  });

  test('ids: stable, positive, distinct; a new date gives new ids', () {
    List<int> ids(DateTime due) => [
      for (final n in ReminderSchedule.plan([_of(_r('a', due))], now: now))
        n.id,
    ];
    final first = ids(DateTime(2027, 5, 1));
    expect(ids(DateTime(2027, 5, 1)), first);
    expect(first.toSet(), hasLength(2));
    expect(first.every((id) => id >= 0 && id <= 0x7fffffff), isTrue);
    expect(
      ids(DateTime(2027, 5, 2)).toSet().intersection(first.toSet()),
      isEmpty,
    );
    // Another owner, vehicle or reminder gives another id.
    int id(String owner, String vehicle, String reminder) =>
        ReminderSchedule.notificationId(
          ownerId: owner,
          vehicleId: vehicle,
          reminderId: reminder,
          dueDate: DateTime(2027, 5, 1),
          moment: ReminderMoment.onDay,
        );
    expect({
      id('a', 'v', 'r'),
      id('b', 'v', 'r'),
      id('a', 'w', 'r'),
      id('a', 'v', 's'),
    }, hasLength(4));
  });

  test('NotificationChanges: cancel what is gone, add what is new', () {
    final plan = ReminderSchedule.plan([
      _of(_r('a', DateTime(2027, 5, 1))),
    ], now: now);
    final keep = plan.first.id;
    final changes = NotificationChanges.between(
      planned: plan,
      scheduledIds: {keep, 42},
    );
    expect(changes.cancel, {42});
    expect(changes.schedule, [plan.last]);
    expect(
      NotificationChanges.between(
        planned: plan,
        scheduledIds: {for (final n in plan) n.id},
      ).isEmpty,
      isTrue,
    );
    expect(
      NotificationChanges.between(
        planned: plan,
        scheduledIds: {for (final n in plan) n.id},
        rescheduleAll: true,
      ).schedule,
      plan,
    );
  });

  group('ReminderPayload', () {
    test('round trip, also with separators in ids', () {
      final p = ReminderPayload.encode(
        ownerId: 'a/b',
        vehicleId: 'v 1',
        reminderId: 'nextService_m1',
      );
      expect(ReminderPayload.decode(p), (
        ownerId: 'a/b',
        vehicleId: 'v 1',
        reminderId: 'nextService_m1',
      ));
    });

    test('anything else is ignored', () {
      for (final p in [
        null,
        '',
        'reminder/a/b',
        'other/a/b/c',
        'reminder/a//c',
        'reminder/a/b/%E0%A4%A',
      ]) {
        expect(ReminderPayload.decode(p), isNull, reason: p);
      }
    });
  });
}
