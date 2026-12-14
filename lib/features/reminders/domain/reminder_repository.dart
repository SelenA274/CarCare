import '../../maintenance/domain/maintenance_record.dart';
import '../../maintenance/domain/maintenance_repository.dart';
import 'reminder.dart';

/// Stores the reminders of the signed-in user's vehicles (F6, REM §9).
///
/// Extends [NextServiceReminderRepository], so the next-service suggestion
/// of the Maintenance Log and of Invoice Scanning keeps working unchanged.
///
/// Like every record write, each method completes only after the server
/// confirmed it, works only while the vehicle is active (REM-FR-10), and
/// fails with a `DataException` otherwise (REM-FR-11):
/// `notFound` when the reminder or vehicle no longer exists,
/// `notAllowedInCurrentState` when the reminder's state does not allow the
/// change (e.g. completing a turned-off reminder) or the vehicle is not
/// active.
///
/// Insurance and licence reminders are written together with the vehicle
/// (`VehicleRepository.saveNewVehicle` / `updateVehicle`); see
/// [syncVehicleDateReminders] for vehicles saved before this feature.
abstract interface class ReminderRepository
    implements NextServiceReminderRepository {
  /// The vehicle's reminders, live, in no particular order.
  Stream<List<Reminder>> watchReminders(String ownerId, String vehicleId);

  /// Turns a reminder off ([enabled] false; only an active one) or on
  /// again (only a turned-off one) (REM-FR-01, REM-FR-04). Doing it twice
  /// succeeds without changes.
  Future<void> setEnabled({
    required String ownerId,
    required String vehicleId,
    required String reminderId,
    required bool enabled,
  });

  /// Marks an insurance or licence reminder as done (REM-FR-05, D5). Only
  /// an active reminder (also when overdue). Marking it again succeeds.
  Future<void> complete({
    required String ownerId,
    required String vehicleId,
    required String reminderId,
  });

  /// Marks a next-service reminder as done and saves the maintenance
  /// record [recordId] linked to it, in one write (REM-FR-05, REM-AC-03).
  ///
  /// [recordId] comes from `MaintenanceRepository.newRecordId` and is kept
  /// for retries: repeating the call after it reached the server succeeds
  /// without a second record. [attachment] is a file already stored for
  /// that record, as in the maintenance form.
  Future<void> completeWithMaintenance({
    required String ownerId,
    required String vehicleId,
    required String reminderId,
    required String recordId,
    required MaintenanceDetails details,
    MaintenanceAttachment? attachment,
  });

  /// Brings the vehicle's insurance and licence reminders in step with its
  /// dates (backfill for vehicles saved before this feature, or edited by
  /// an older version of the app). Writes only what differs; returns
  /// whether something was written. Does nothing for a vehicle that is not
  /// active.
  Future<bool> syncVehicleDateReminders({
    required String ownerId,
    required String vehicleId,
  });
}
