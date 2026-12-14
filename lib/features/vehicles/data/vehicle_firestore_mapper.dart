import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/vehicle.dart';

/// Firestore field names of `users/{uid}/vehicles/{vehicleId}`.
///
/// Must stay in sync with `firestore.rules` (the rules list every allowed
/// field).
abstract final class VehicleFields {
  static const ownerId = 'ownerId';
  static const make = 'make';
  static const model = 'model';
  static const year = 'year';
  static const licensePlate = 'licensePlate';
  static const odometerKm = 'odometerKm';
  static const fuelType = 'fuelType';
  static const insuranceExpiry = 'insuranceExpiry';
  static const licenseExpiry = 'licenseExpiry';
  static const imagePath = 'imagePath';
  static const status = 'status';
  static const createdAt = 'createdAt';
  static const updatedAt = 'updatedAt';
}

/// Converts between [Vehicle] and its Firestore document.
///
/// Dates are stored as `YYYY-MM-DD` strings: they are calendar dates, and a
/// timestamp would shift the day across time zones.
abstract final class VehicleFirestoreMapper {
  /// The editable fields. Every optional field is always written (as
  /// `null` when empty), so clearing a value also clears it in Firestore.
  static Map<String, Object?> detailsToMap(
    VehicleDetails details, {
    required String? imagePath,
  }) => {
    VehicleFields.make: details.make,
    VehicleFields.model: details.model,
    VehicleFields.year: details.year,
    VehicleFields.licensePlate: details.licensePlate,
    VehicleFields.odometerKm: details.odometerKm,
    VehicleFields.fuelType: details.fuelType?.name,
    VehicleFields.insuranceExpiry: formatDate(details.insuranceExpiry),
    VehicleFields.licenseExpiry: formatDate(details.licenseExpiry),
    VehicleFields.imagePath: imagePath,
  };

  static Vehicle fromDocument(String id, Map<String, dynamic> data) => Vehicle(
    id: id,
    ownerId: data[VehicleFields.ownerId] as String? ?? '',
    details: VehicleDetails(
      make: data[VehicleFields.make] as String? ?? '',
      model: data[VehicleFields.model] as String? ?? '',
      year: (data[VehicleFields.year] as num?)?.toInt() ?? 0,
      licensePlate: data[VehicleFields.licensePlate] as String?,
      odometerKm: (data[VehicleFields.odometerKm] as num?)?.toInt(),
      fuelType: _enumByName(
        FuelType.values,
        data[VehicleFields.fuelType] as String?,
      ),
      insuranceExpiry: parseDate(
        data[VehicleFields.insuranceExpiry] as String?,
      ),
      licenseExpiry: parseDate(data[VehicleFields.licenseExpiry] as String?),
    ),
    status: statusFromName(data[VehicleFields.status] as String?),
    imagePath: data[VehicleFields.imagePath] as String?,
    createdAt: (data[VehicleFields.createdAt] as Timestamp?)?.toDate(),
  );

  /// An unknown or missing status is treated as archived: read-only and
  /// never offered as an active vehicle.
  static VehicleStatus statusFromName(String? name) =>
      _enumByName(VehicleStatus.values, name) ?? VehicleStatus.archived;

  static String? formatDate(DateTime? date) {
    if (date == null) return null;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${date.year.toString().padLeft(4, '0')}-'
        '${two(date.month)}-${two(date.day)}';
  }

  static DateTime? parseDate(String? value) {
    if (value == null) return null;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
    if (match == null) return null;
    return DateTime(
      int.parse(match[1]!),
      int.parse(match[2]!),
      int.parse(match[3]!),
    );
  }

  static T? _enumByName<T extends Enum>(List<T> values, String? name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return null;
  }
}
