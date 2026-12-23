import 'package:flutter/foundation.dart';

/// Vehicle lifecycle state (GAR §9.1: active / archived / deleted).
///
/// * [active]: listed in the Active tab, editable, selectable on the
///   dashboard.
/// * [archived]: listed in the Archive tab with its history, read-only, no
///   active reminders (GAR-FR-08). There is no restore in this release.
/// * [deleted]: the owner confirmed permanent deletion and it is in
///   progress. The vehicle is hidden everywhere and its files and sub-data
///   are being removed; the record itself is removed last (GAR-FR-09). An
///   interrupted deletion is resumed automatically.
enum VehicleStatus { active, archived, deleted }

/// The five vehicle types (FR-006, GAR-FR-13, OQ-17). The type decides which
/// fields SCR-04 asks for and what the fuel screens show.
enum VehicleType {
  petrol,
  diesel,
  hybrid,
  plugInHybrid,
  electric;

  /// Both hybrid types also need a [Powertrain] (GAR-FR-13).
  bool get needsPowertrain => this == hybrid || this == plugInHybrid;

  /// Battery capacity is asked for electric vehicles only (GAR-FR-01).
  bool get hasBatteryCapacity => this == electric;

  /// Refuels can be recorded for every type except electric (FR-017).
  bool get canRefuel => this != electric;

  /// Charges can be recorded for the types that plug in (FUEL-FR-11).
  bool get canCharge => this == electric || this == plugInHybrid;

  /// Kilometres per litre are meant for petrol, diesel and hybrid (FR-018).
  /// A plug-in hybrid also drives on electricity, so the odometer cannot
  /// tell how far it drove on fuel (FR-041).
  bool get showsFuelConsumption => canRefuel && this != plugInHybrid;

  /// kWh/100 km are calculated for electric vehicles only (FR-040).
  bool get showsElectricConsumption => this == electric;

  /// A plug-in hybrid gets one estimated energy cost per 100 km instead of
  /// separate consumption figures (FR-041, FUEL-FR-19).
  bool get showsEnergyCost => this == plugInHybrid;
}

/// What a hybrid or plug-in hybrid combines (FR-006, GAR-FR-13).
enum Powertrain { electricPetrol, electricDiesel }

/// The user-editable fields of a vehicle (GAR-FR-01, SCR-04).
///
/// [make], [model], [year] and [vehicleType] are required, and [powertrain]
/// for both hybrid types; every other field is optional. Dates are calendar dates without a time of day.
@immutable
class VehicleDetails {
  const VehicleDetails({
    required this.make,
    required this.model,
    required this.year,
    required this.vehicleType,
    this.powertrain,
    this.batteryCapacityKwh,
    this.licensePlate,
    this.odometerKm,
    this.insuranceExpiry,
    this.licenseExpiry,
  });

  final String make;
  final String model;
  final int year;
  final VehicleType vehicleType;

  /// Set exactly when [VehicleType.needsPowertrain].
  final Powertrain? powertrain;

  /// Battery capacity in kWh, for an electric vehicle only.
  final double? batteryCapacityKwh;
  final String? licensePlate;

  /// Current odometer reading in km. Never negative (GAR-FR-06).
  final int? odometerKm;

  /// Source for the insurance reminder (F3, REM-FR-01).
  final DateTime? insuranceExpiry;

  /// Source for the vehicle-licence reminder (F3, REM-FR-01).
  final DateTime? licenseExpiry;

  @override
  bool operator ==(Object other) =>
      other is VehicleDetails &&
      other.make == make &&
      other.model == model &&
      other.year == year &&
      other.vehicleType == vehicleType &&
      other.powertrain == powertrain &&
      other.batteryCapacityKwh == batteryCapacityKwh &&
      other.licensePlate == licensePlate &&
      other.odometerKm == odometerKm &&
      other.insuranceExpiry == insuranceExpiry &&
      other.licenseExpiry == licenseExpiry;

  @override
  int get hashCode => Object.hash(
    make,
    model,
    year,
    vehicleType,
    powertrain,
    batteryCapacityKwh,
    licensePlate,
    odometerKm,
    insuranceExpiry,
    licenseExpiry,
  );
}

/// A vehicle owned by one user (GAR §9.1).
///
/// [id] never changes, so features F2–F6 can reference the vehicle by it.
@immutable
class Vehicle {
  const Vehicle({
    required this.id,
    required this.ownerId,
    required this.details,
    required this.status,
    this.imagePath,
    this.createdAt,
  });

  final String id;

  /// The owner's account id (Firebase uid).
  final String ownerId;
  final VehicleDetails details;
  final VehicleStatus status;

  /// Storage path of the vehicle image, or `null`. Never a URL.
  final String? imagePath;
  final DateTime? createdAt;

  bool get isActive => status == VehicleStatus.active;
  bool get isArchived => status == VehicleStatus.archived;

  /// Display name, e.g. "Toyota Corolla".
  String get displayName => '${details.make} ${details.model}';

  @override
  bool operator ==(Object other) =>
      other is Vehicle &&
      other.id == id &&
      other.ownerId == ownerId &&
      other.details == details &&
      other.status == status &&
      other.imagePath == imagePath &&
      other.createdAt == createdAt;

  @override
  int get hashCode =>
      Object.hash(id, ownerId, details, status, imagePath, createdAt);
}
