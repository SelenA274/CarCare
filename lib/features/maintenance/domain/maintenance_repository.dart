import 'maintenance_record.dart';

/// Stores the maintenance records of the signed-in user's vehicles
/// (`users/{uid}/vehicles/{vehicleId}/maintenance/{recordId}`).
///
/// Every write completes only after the server confirmed it and fails with
/// a `DataException` otherwise (MNT-FR-10). Records can be added or changed
/// only while the vehicle is active.
abstract interface class MaintenanceRepository {
  /// The vehicle's records, live, in no particular order.
  Stream<List<MaintenanceRecord>> watchRecords(
    String ownerId,
    String vehicleId,
  );

  /// A new record id, kept by the form for every retry (NFR-09).
  String newRecordId(String ownerId, String vehicleId);

  /// Creates ([isNew]) or updates the record. Editing updates the same
  /// record and never creates a second one (MNT-FR-06).
  Future<void> saveRecord({
    required String ownerId,
    required String vehicleId,
    required String recordId,
    required bool isNew,
    required MaintenanceDetails details,
    required MaintenanceAttachment? attachment,
  });

  /// Deletes the record together with its attachment file (MNT-FR-06).
  Future<void> deleteRecord({
    required String ownerId,
    required String vehicleId,
    required String recordId,
  });
}

/// Saves the next-service reminder the user accepts after recording a
/// periodic service (FR-036, REM-FR-02). Only the reminder record is
/// created here; listing and notifying belong to Service Reminders (F3).
abstract interface class NextServiceReminderRepository {
  /// Creates the reminder for [recordId] due on [dueDate]. Saving again for
  /// the same record updates the same reminder (no duplicates).
  Future<void> saveNextServiceReminder({
    required String ownerId,
    required String vehicleId,
    required String recordId,
    required DateTime dueDate,
  });
}
