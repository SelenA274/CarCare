import 'package:car_care/features/reminders/application/vehicle_reminder_backfill.dart';
import 'package:car_care/features/reminders/domain/reminder.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_record_repositories.dart';

Vehicle _vehicle(
  String id, {
  DateTime? insurance,
  DateTime? license,
  VehicleStatus status = VehicleStatus.active,
}) => Vehicle(
  id: id,
  ownerId: 'alice',
  status: status,
  details: VehicleDetails(
    make: 'Toyota',
    model: 'Corolla',
    year: 2020,
    vehicleType: VehicleType.petrol,
    insuranceExpiry: insurance,
    licenseExpiry: license,
  ),
);

Reminder _dateReminder(
  ReminderType type,
  DateTime due, {
  String vehicleId = 'v1',
  ReminderStatus status = ReminderStatus.active,
}) => Reminder(
  id: ReminderIds.ofVehicleDate(type),
  vehicleId: vehicleId,
  type: type,
  dueDate: due,
  status: status,
  sourceId: ReminderIds.sourceOfVehicleDate(type),
);

void main() {
  final insurance = DateTime(2027, 3, 31);
  final license = DateTime(2027, 6, 30);

  group('needsSync (REM-FR-01, D2)', () {
    test('a vehicle without dates and reminders is in step', () {
      expect(VehicleReminderBackfill.needsSync(_vehicle('v1'), []), isFalse);
    });

    test('missing reminders for its dates', () {
      expect(
        VehicleReminderBackfill.needsSync(
          _vehicle('v1', insurance: insurance),
          [],
        ),
        isTrue,
      );
    });

    test('reminders matching the dates, whatever their status', () {
      expect(
        VehicleReminderBackfill.needsSync(
          _vehicle('v1', insurance: insurance, license: license),
          [
            _dateReminder(
              ReminderType.insurance,
              insurance,
              status: ReminderStatus.completed,
            ),
            _dateReminder(
              ReminderType.license,
              license,
              status: ReminderStatus.cancelled,
            ),
            // Next-service reminders are not the backfill's business.
            Reminder(
              id: 'nextService_m1',
              vehicleId: 'v1',
              type: ReminderType.nextService,
              dueDate: DateTime(2027),
              status: ReminderStatus.active,
              sourceId: 'm1',
            ),
          ],
        ),
        isFalse,
      );
    });

    test('a changed date or a removed date', () {
      expect(
        VehicleReminderBackfill.needsSync(
          _vehicle('v1', insurance: DateTime(2027, 4, 1)),
          [_dateReminder(ReminderType.insurance, insurance)],
        ),
        isTrue,
      );
      expect(
        VehicleReminderBackfill.needsSync(_vehicle('v1'), [
          _dateReminder(ReminderType.license, license),
        ]),
        isTrue,
      );
    });
  });

  group('run', () {
    late FakeReminderRepository repo;
    late VehicleReminderBackfill backfill;

    setUp(() {
      repo = FakeReminderRepository();
      backfill = VehicleReminderBackfill(repo);
    });

    test('syncs only active vehicles that need it, once', () async {
      repo.seed(
        'alice',
        _dateReminder(ReminderType.insurance, insurance, vehicleId: 'v2'),
      );
      final vehicles = [
        _vehicle('v1', insurance: insurance),
        _vehicle('v2', insurance: insurance),
        _vehicle('v3', license: license, status: VehicleStatus.archived),
      ];
      await backfill.run('alice', vehicles);
      expect(repo.syncedVehicles, ['v1']);
      await backfill.run('alice', vehicles);
      expect(repo.syncedVehicles, ['v1'], reason: 'checked once');
    });

    test('a changed date is checked again', () async {
      await backfill.run('alice', [_vehicle('v1', insurance: insurance)]);
      await backfill.run('alice', [_vehicle('v1', license: license)]);
      expect(repo.syncedVehicles, ['v1', 'v1']);
    });

    test('a failure is silent and retried on the next run', () async {
      repo.failure = DataFailure.network;
      await backfill.run('alice', [_vehicle('v1', insurance: insurance)]);
      expect(repo.syncedVehicles, isEmpty);
      repo.failure = null;
      await backfill.run('alice', [_vehicle('v1', insurance: insurance)]);
      expect(repo.syncedVehicles, ['v1']);
    });

    test('clear forgets the checked vehicles', () async {
      final v = [_vehicle('v1', insurance: insurance)];
      await backfill.run('alice', v);
      backfill.clear();
      await backfill.run('alice', v);
      expect(repo.syncedVehicles, ['v1', 'v1']);
    });
  });
}
