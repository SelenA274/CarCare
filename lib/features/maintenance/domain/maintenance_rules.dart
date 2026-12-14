import 'dart:math';

import '../../../shared/files/attachment.dart';
import '../../../shared/formatting/calendar_date.dart';
import '../../vehicles/domain/vehicle_storage_paths.dart';

/// Storage layout and product rules of the Maintenance Log.
abstract final class MaintenanceRules {
  /// FR-036 / REM-FR-02: the next service is suggested 6 months after a
  /// periodic service; the user can change the date.
  static const int nextServiceMonths = 6;

  static DateTime suggestedNextService(DateTime serviceDate) =>
      CalendarDate.addMonths(serviceDate, nextServiceMonths);

  /// A new, unique path for a record's attachment, inside the vehicle's
  /// folder (so deleting the vehicle removes it, GAR-FR-09):
  /// `users/{uid}/vehicles/{vehicleId}/maintenance/{recordId}/{20 chars}.ext`.
  /// A replaced attachment always gets a new path.
  static String newAttachmentPath(
    String ownerId,
    String vehicleId,
    String recordId,
    AttachmentType type, {
    Random? random,
  }) {
    const alphabet =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final r = random ?? Random.secure();
    final name = String.fromCharCodes(
      List.generate(20, (_) => alphabet.codeUnitAt(r.nextInt(alphabet.length))),
    );
    return '${VehicleStoragePaths.vehicleFolder(ownerId, vehicleId)}'
        '/maintenance/$recordId/$name.${type.extension}';
  }
}
