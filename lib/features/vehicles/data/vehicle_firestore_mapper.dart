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

  /// The vehicle type (PRD v1.1); the stored name is kept from v1.0.
  static const fuelType = 'fuelType';
  static const powertrain = 'powertrain';
  static const batteryCapacityKwh = 'batteryCapacityKwh';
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
    VehicleFields.fuelType: details.vehicleType.name,
    VehicleFields.powertrain: details.powertrain?.name,
    VehicleFields.batteryCapacityKwh: details.batteryCapacityKwh,
    VehicleFields.insuranceExpiry: formatDate(details.insuranceExpiry),
    VehicleFields.licenseExpiry: formatDate(details.licenseExpiry),
    VehicleFields.imagePath: imagePath,
  };

  /// Throws a [FormatException] without a valid vehicle type. The rules
  /// never store such a vehicle, and a guessed type would show wrong data.
  static Vehicle fromDocument(String id, Map<String, dynamic> data) => Vehicle(
    id: id,
    ownerId: data[VehicleFields.ownerId] as String? ?? '',
    details: VehicleDetails(
      make: data[VehicleFields.make] as String? ?? '',
      model: data[VehicleFields.model] as String? ?? '',
      year: (data[VehicleFields.year] as num?)?.toInt() ?? 0,
      licensePlate: data[VehicleFields.licensePlate] as String?,
      odometerKm: (data[VehicleFields.odometerKm] as num?)?.toInt(),
      vehicleType:
          _enumByName(
            VehicleType.values,
            data[VehicleFields.fuelType] as String?,
          ) ??
          (throw const FormatException('Vehicle without a valid type')),
      powertrain: _enumByName(
        Powertrain.values,
        data[VehicleFields.powertrain] as String?,
      ),
      batteryCapacityKwh: (data[VehicleFields.batteryCapacityKwh] as num?)
          ?.toDouble(),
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
