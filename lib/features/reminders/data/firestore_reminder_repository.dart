import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../shared/data/data_failure.dart';
import '../../../shared/data/vehicle_record_store.dart';
import '../../../shared/formatting/calendar_date.dart';
import '../../maintenance/data/firestore_maintenance_repository.dart';
import '../../maintenance/domain/maintenance_record.dart';
import '../domain/reminder.dart';
import '../domain/reminder_repository.dart';

/// Firestore field names of a reminder (REM §9.1). The document also has
/// `ownerId`, `vehicleId`, `createdAt` and `updatedAt` like every record.
abstract final class ReminderFields {
  static const type = 'type';
  static const dueDate = 'dueDate';
  static const status = 'status';
  static const sourceType = 'sourceType';
  static const sourceId = 'sourceId';
  static const completedRecordId = 'completedRecordId';

  /// [sourceType] of the insurance and licence reminders.
  static const vehicleSource = 'vehicle';

  /// [sourceType] of next-service reminders.
  static const maintenanceSource = 'maintenance';
}

/// Converts reminders from Firestore maps. Pure, unit-tested.
abstract final class ReminderMapper {
  /// `null` when the document is not a valid reminder.
  static Reminder? fromMap(String id, Map<String, dynamic> data) {
    final type = _byName(ReminderType.values, data[ReminderFields.type]);
    final status = _byName(ReminderStatus.values, data[ReminderFields.status]);
    final dueDate = CalendarDate.parse(data[ReminderFields.dueDate]);
    final sourceId = data[ReminderFields.sourceId];
    final vehicleId = data[VehicleRecordStore.vehicleIdField];
    if (type == null ||
        status == null ||
        dueDate == null ||
        sourceId is! String ||
        vehicleId is! String) {
      return null;
    }
    final completed = data[ReminderFields.completedRecordId];
    return Reminder(
      id: id,
      vehicleId: vehicleId,
      type: type,
      dueDate: dueDate,
      status: status,
      sourceId: sourceId,
      completedRecordId: completed is String ? completed : null,
    );
  }

  /// The fields of a new insurance or licence reminder.
  static Map<String, Object?> vehicleDateFields(
    ReminderType type, {
    required DateTime dueDate,
    required ReminderStatus status,
  }) => {
    ReminderFields.type: type.name,
    ReminderFields.dueDate: CalendarDate.format(dueDate),
    ReminderFields.status: status.name,
    ReminderFields.sourceType: ReminderFields.vehicleSource,
    ReminderFields.sourceId: ReminderIds.sourceOfVehicleDate(type),
  };

  static T? _byName<T extends Enum>(List<T> values, Object? name) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return null;
  }
}

/// Keeps a vehicle's insurance and licence reminders in step with its
/// dates inside the transaction that writes the vehicle (REM-FR-01/04), so
/// the vehicle and its reminders never disagree.
///
/// Firestore transactions read everything before writing: call [read]
/// before the first write, then [write] with what it returned.
abstract final class VehicleDateReminderWrites {
  static DocumentReference<Map<String, dynamic>> _ref(
    DocumentReference<Map<String, dynamic>> vehicleRef,
    ReminderType type,
  ) => vehicleRef
      .collection(FirestoreNextServiceReminderRepository.collection)
      .doc(ReminderIds.ofVehicleDate(type));

  /// The stored insurance and licence reminders, in
  /// [ReminderIds.vehicleDateTypes] order.
  static Future<List<DocumentSnapshot<Map<String, dynamic>>>> read(
    Transaction tx,
    DocumentReference<Map<String, dynamic>> vehicleRef,
  ) => Future.wait([
    for (final type in ReminderIds.vehicleDateTypes)
      tx.get(_ref(vehicleRef, type)),
  ]);

  /// Writes what [VehicleDateReminderPlan] decides for each date in
  /// [vehicleData] (the stored `YYYY-MM-DD` strings). Returns whether
  /// anything was written.
  static bool write(
    Transaction tx, {
    required DocumentReference<Map<String, dynamic>> vehicleRef,
    required String ownerId,
    required String vehicleId,
    required Map<String, Object?> vehicleData,
    required List<DocumentSnapshot<Map<String, dynamic>>> existing,
  }) {
    var changed = false;
    for (final (i, type) in ReminderIds.vehicleDateTypes.indexed) {
      final snapshot = existing[i];
      // A date the reminder rules would not accept (outside 1900–9999)
      // gets no reminder, so it never blocks saving the vehicle.
      final date = CalendarDate.parse(
        vehicleData[ReminderIds.sourceOfVehicleDate(type)],
      );
      final stored = snapshot.data();
      final plan = VehicleDateReminderPlan.of(
        date: date,
        existing: stored == null
            ? null
            : (
                dueDate: CalendarDate.parse(stored[ReminderFields.dueDate]),
                status: ReminderMapper._byName(
                  ReminderStatus.values,
                  stored[ReminderFields.status],
                ),
              ),
      );
      final ref = _ref(vehicleRef, type);
      switch (plan.action) {
        case VehicleDateReminderAction.none:
          continue;
        case VehicleDateReminderAction.delete:
          tx.delete(ref);
        case VehicleDateReminderAction.create:
          tx.set(ref, {
            ...ReminderMapper.vehicleDateFields(
              type,
              dueDate: plan.dueDate!,
              status: plan.status!,
            ),
            VehicleRecordStore.ownerIdField: ownerId,
            VehicleRecordStore.vehicleIdField: vehicleId,
            VehicleRecordStore.createdAtField: FieldValue.serverTimestamp(),
            VehicleRecordStore.updatedAtField: FieldValue.serverTimestamp(),
          });
        case VehicleDateReminderAction.update:
          tx.update(ref, {
            ...ReminderMapper.vehicleDateFields(
              type,
              dueDate: plan.dueDate!,
              status: plan.status!,
            ),
            VehicleRecordStore.updatedAtField: FieldValue.serverTimestamp(),
          });
      }
      changed = true;
    }
    return changed;
  }
}

/// [ReminderRepository] backed by Cloud Firestore. The next-service
/// suggestion is saved as before ([FirestoreNextServiceReminderRepository]).
class FirestoreReminderRepository extends FirestoreNextServiceReminderRepository
    implements ReminderRepository {
  FirestoreReminderRepository({super.firestore})
    : _store = VehicleRecordStore(
        firestore: firestore,
        collection: FirestoreNextServiceReminderRepository.collection,
      );

  final VehicleRecordStore _store;

  static const String _collection =
      FirestoreNextServiceReminderRepository.collection;

  @override
  Stream<List<Reminder>> watchReminders(String ownerId, String vehicleId) =>
      _store.watch(ownerId, vehicleId, ReminderMapper.fromMap);

  @override
  Future<void> setEnabled({
    required String ownerId,
    required String vehicleId,
    required String reminderId,
    required bool enabled,
  }) => _changeStatus(
    ownerId: ownerId,
    vehicleId: vehicleId,
    reminderId: reminderId,
    operation: enabled ? 'enable' : 'disable',
    target: enabled ? ReminderStatus.active : ReminderStatus.cancelled,
    from: enabled ? ReminderStatus.cancelled : ReminderStatus.active,
    allowNextService: true,
  );

  @override
  Future<void> complete({
    required String ownerId,
    required String vehicleId,
    required String reminderId,
  }) => _changeStatus(
    ownerId: ownerId,
    vehicleId: vehicleId,
    reminderId: reminderId,
    operation: 'complete',
    target: ReminderStatus.completed,
    from: ReminderStatus.active,
    // A next-service reminder is completed with its maintenance record.
    allowNextService: false,
  );

  /// Moves the reminder from [from] to [target]; already in [target]
  /// succeeds without writing (double tap, retry).
  Future<void> _changeStatus({
    required String ownerId,
    required String vehicleId,
    required String reminderId,
    required String operation,
    required ReminderStatus target,
    required ReminderStatus from,
    required bool allowNextService,
  }) => _store.runVehicleTransaction(
    ownerId: ownerId,
    vehicleId: vehicleId,
    operation: operation,
    action: (tx, collectionOf, _) async {
      final ref = collectionOf(_collection).doc(reminderId);
      final snapshot = await tx.get(ref);
      final data = snapshot.data();
      final reminder = data == null
          ? null
          : ReminderMapper.fromMap(reminderId, data);
      if (reminder == null) return DataFailure.notFound;
      if (!allowNextService && !reminder.isFromVehicleDate) {
        return DataFailure.notAllowedInCurrentState;
      }
      if (reminder.status == target) return null;
      if (reminder.status != from) return DataFailure.notAllowedInCurrentState;
      tx.update(ref, {
        ReminderFields.status: target.name,
        VehicleRecordStore.updatedAtField: FieldValue.serverTimestamp(),
      });
      return null;
    },
  );

  @override
  Future<void> completeWithMaintenance({
    required String ownerId,
    required String vehicleId,
    required String reminderId,
    required String recordId,
    required MaintenanceDetails details,
    MaintenanceAttachment? attachment,
  }) => _store.runVehicleTransaction(
    ownerId: ownerId,
    vehicleId: vehicleId,
    operation: 'completeWithRecord',
    action: (tx, collectionOf, _) async {
      final reminderRef = collectionOf(_collection).doc(reminderId);
      final recordRef = collectionOf(FirestoreMaintenanceRepository.collection)
          .doc(recordId);
      final reminderSnapshot = await tx.get(reminderRef);
      final recordSnapshot = await tx.get(recordRef);
      final data = reminderSnapshot.data();
      final reminder = data == null
          ? null
          : ReminderMapper.fromMap(reminderId, data);
      if (reminder == null) return DataFailure.notFound;
      if (reminder.type != ReminderType.nextService) {
        return DataFailure.notAllowedInCurrentState;
      }
      // A retry after the server already confirmed this completion.
      if (reminder.status == ReminderStatus.completed &&
          reminder.completedRecordId == recordId) {
        return null;
      }
      if (reminder.status != ReminderStatus.active || recordSnapshot.exists) {
        return DataFailure.notAllowedInCurrentState;
      }
      tx.set(recordRef, {
        ...MaintenanceMapper.toMap(details, attachment),
        MaintenanceFields.source: MaintenanceSource.manual.name,
        VehicleRecordStore.ownerIdField: ownerId,
        VehicleRecordStore.vehicleIdField: vehicleId,
        VehicleRecordStore.createdAtField: FieldValue.serverTimestamp(),
        VehicleRecordStore.updatedAtField: FieldValue.serverTimestamp(),
      });
      tx.update(reminderRef, {
        ReminderFields.status: ReminderStatus.completed.name,
        ReminderFields.completedRecordId: recordId,
        VehicleRecordStore.updatedAtField: FieldValue.serverTimestamp(),
      });
      return null;
    },
  );

  @override
  Future<bool> syncVehicleDateReminders({
    required String ownerId,
    required String vehicleId,
  }) async {
    var changed = false;
    try {
      await _store.runVehicleTransaction(
        ownerId: ownerId,
        vehicleId: vehicleId,
        operation: 'syncVehicleDates',
        action: (tx, collectionOf, vehicle) async {
          final vehicleRef = collectionOf(_collection).parent!;
          final existing = await VehicleDateReminderWrites.read(tx, vehicleRef);
          changed = VehicleDateReminderWrites.write(
            tx,
            vehicleRef: vehicleRef,
            ownerId: ownerId,
            vehicleId: vehicleId,
            vehicleData: vehicle,
            existing: existing,
          );
          return null;
        },
      );
    } on DataException catch (e) {
      // An archived vehicle gets no reminders (REM-FR-10); a vehicle that
      // is gone has nothing to sync.
      if (e.failure == DataFailure.notAllowedInCurrentState ||
          e.failure == DataFailure.notFound) {
        return false;
      }
      rethrow;
    }
    return changed;
  }
}
