import 'package:car_care/features/reminders/data/firestore_reminder_repository.dart';
import 'package:car_care/features/reminders/domain/reminder.dart';
import 'package:flutter_test/flutter_test.dart';

Reminder _r(
  String id, {
  DateTime? due,
  ReminderStatus status = ReminderStatus.active,
  ReminderType type = ReminderType.nextService,
}) => Reminder(
  id: id,
  vehicleId: 'v1',
  type: type,
  dueDate: due ?? DateTime(2027, 1, 10),
  status: status,
  sourceId: 'm1',
);

void main() {
  final today = DateTime(2027, 1, 10, 15, 30);

  group('Reminder.stateOn (D3, REM-FR-07)', () {
    test(
      'active: upcoming on the due day and after; overdue the day after',
      () {
        expect(
          _r('a', due: DateTime(2027, 1, 10)).stateOn(today),
          ReminderState.upcoming,
        );
        expect(
          _r('a', due: DateTime(2027, 2, 1)).stateOn(today),
          ReminderState.upcoming,
        );
        expect(
          _r('a', due: DateTime(2027, 1, 9)).stateOn(today),
          ReminderState.overdue,
        );
      },
    );

    test('completed and turned off are never overdue', () {
      final past = DateTime(2020);
      expect(
        _r('a', due: past, status: ReminderStatus.completed).stateOn(today),
        ReminderState.completed,
      );
      expect(
        _r('a', due: past, status: ReminderStatus.cancelled).stateOn(today),
        ReminderState.disabled,
      );
    });

    test('actions follow the status', () {
      final active = _r('a');
      final off = _r('a', status: ReminderStatus.cancelled);
      final done = _r('a', status: ReminderStatus.completed);
      expect(
        [active.canComplete, active.canDisable, active.canEnable],
        [true, true, false],
      );
      expect(
        [off.canComplete, off.canDisable, off.canEnable],
        [false, false, true],
      );
      expect(
        [done.canComplete, done.canDisable, done.canEnable],
        [false, false, false],
      );
    });
  });

  test('ReminderIds', () {
    expect(ReminderIds.nextService('m1'), 'nextService_m1');
    expect(ReminderIds.ofVehicleDate(ReminderType.insurance), 'insurance');
    expect(ReminderIds.ofVehicleDate(ReminderType.license), 'license');
    expect(
      ReminderIds.sourceOfVehicleDate(ReminderType.license),
      'licenseExpiry',
    );
    expect(
      () => ReminderIds.ofVehicleDate(ReminderType.nextService),
      throwsArgumentError,
    );
  });

  group('ReminderLists (REM-FR-08, D10)', () {
    final lists = ReminderLists.of([
      _r('late2', due: DateTime(2027, 1, 5)),
      _r('late1', due: DateTime(2026, 12, 1)),
      _r('off', due: DateTime(2027, 1, 11), status: ReminderStatus.cancelled),
      _r('soon3', due: DateTime(2027, 3, 1)),
      _r('soon1', due: DateTime(2027, 1, 10)),
      _r('soon2', due: DateTime(2027, 2, 1)),
      _r('soon4', due: DateTime(2027, 4, 1)),
      _r('done1', due: DateTime(2026, 1, 1), status: ReminderStatus.completed),
      _r('done2', due: DateTime(2026, 6, 1), status: ReminderStatus.completed),
    ], today);

    List<String> ids(List<Reminder> l) => [for (final r in l) r.id];

    test('tabs and order', () {
      expect(ids(lists.upcoming), ['soon1', 'soon2', 'soon3', 'soon4', 'off']);
      expect(ids(lists.overdue), ['late1', 'late2']);
      expect(ids(lists.completed), ['done2', 'done1']);
    });

    test('dashboard: all overdue, then the next 3 active', () {
      expect(ids(lists.forDashboard()), [
        'late1',
        'late2',
        'soon1',
        'soon2',
        'soon3',
      ]);
      expect(ids(lists.forDashboard(maxUpcoming: 1)), [
        'late1',
        'late2',
        'soon1',
      ]);
    });
  });

  group('VehicleDateReminderPlan (REM-FR-01/04, D4)', () {
    final date = DateTime(2027, 3, 31);
    VehicleDateReminderPlan plan(
      DateTime? d, [
      DateTime? stored,
      ReminderStatus? status,
    ]) => VehicleDateReminderPlan.of(
      date: d,
      existing: stored == null && status == null
          ? null
          : (dueDate: stored, status: status),
    );

    test('no date', () {
      expect(plan(null).action, VehicleDateReminderAction.none);
      expect(
        plan(null, date, ReminderStatus.completed).action,
        VehicleDateReminderAction.delete,
      );
    });

    test('new date creates an active reminder, also when already past', () {
      final p = plan(DateTime(2020, 1, 1, 13));
      expect(p.action, VehicleDateReminderAction.create);
      expect(p.dueDate, DateTime(2020, 1, 1));
      expect(p.status, ReminderStatus.active);
    });

    test('same date changes nothing, whatever the status', () {
      for (final s in ReminderStatus.values) {
        expect(plan(date, date, s).changesSomething, isFalse, reason: '$s');
      }
    });

    test('changed date: done becomes active, off stays off', () {
      final next = DateTime(2028, 3, 31);
      final done = plan(next, date, ReminderStatus.completed);
      expect(done.action, VehicleDateReminderAction.update);
      expect(done.dueDate, next);
      expect(done.status, ReminderStatus.active);
      expect(
        plan(next, date, ReminderStatus.cancelled).status,
        ReminderStatus.cancelled,
      );
      expect(
        plan(next, date, ReminderStatus.active).status,
        ReminderStatus.active,
      );
    });

    test('a damaged stored reminder is rewritten', () {
      final p = plan(date, null, ReminderStatus.active);
      expect(p.action, VehicleDateReminderAction.update);
      expect(p.status, ReminderStatus.active);
    });
  });

  group('ReminderMapper', () {
    Map<String, dynamic> doc() => {
      'ownerId': 'alice',
      'vehicleId': 'v1',
      ...ReminderMapper.vehicleDateFields(
        ReminderType.insurance,
        dueDate: DateTime(2027, 3, 31),
        status: ReminderStatus.active,
      ),
    };

    test('round trip of a vehicle-date reminder', () {
      expect(doc()['dueDate'], '2027-03-31');
      expect(doc()['sourceType'], 'vehicle');
      expect(
        ReminderMapper.fromMap('insurance', doc()),
        Reminder(
          id: 'insurance',
          vehicleId: 'v1',
          type: ReminderType.insurance,
          dueDate: DateTime(2027, 3, 31),
          status: ReminderStatus.active,
          sourceId: 'insuranceExpiry',
        ),
      );
    });

    test('completedRecordId is read', () {
      final r = ReminderMapper.fromMap('nextService_m1', {
        ...doc(),
        'type': 'nextService',
        'status': 'completed',
        'sourceId': 'm1',
        'completedRecordId': 'm2',
      });
      expect(r?.completedRecordId, 'm2');
      expect(r?.isFromVehicleDate, isFalse);
    });

    test('invalid documents are skipped', () {
      for (final bad in <Map<String, dynamic>>[
        {...doc(), 'type': 'oil'},
        {...doc(), 'status': 'overdue'},
        {...doc(), 'dueDate': '31/03/2027'},
        {...doc(), 'dueDate': null},
        {...doc(), 'sourceId': 3},
        {...doc()}..remove('vehicleId'),
      ]) {
        expect(
          ReminderMapper.fromMap('insurance', bad),
          isNull,
          reason: '$bad',
        );
      }
    });
  });
}
