import 'dart:math';

import '../../../shared/files/attachment.dart';

/// File-storage layout for vehicle files.
///
/// Every file of a vehicle lives under [vehicleFolder], so permanent
/// deletion removes all of them at once (GAR-FR-09). F2 and F6 add their
/// files below the same folder (`maintenance/…`, `invoices/…`).
abstract final class VehicleStoragePaths {
  static String vehicleFolder(String ownerId, String vehicleId) =>
      'users/$ownerId/vehicles/$vehicleId';

  /// A new, unique path for a vehicle image. A replaced image always gets a
  /// new path, so an upload never overwrites the image that is still in use.
  static String newImagePath(
    String ownerId,
    String vehicleId,
    AttachmentType type, {
    Random? random,
  }) =>
      '${vehicleFolder(ownerId, vehicleId)}/image/'
      '${_randomName(random ?? Random.secure())}.${type.extension}';

  static String _randomName(Random random) {
    const alphabet =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    return String.fromCharCodes(
      List.generate(
        20,
        (_) => alphabet.codeUnitAt(random.nextInt(alphabet.length)),
      ),
    );
  }
}
