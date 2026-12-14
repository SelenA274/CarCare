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

/// Fuel types offered in SCR-04 (confirmed by the product owner).
enum FuelType { petrol, diesel, hybrid, electric }

/// The user-editable fields of a vehicle (GAR-FR-01, SCR-04).
///
/// [make], [model] and [year] are required; every other field is optional.
/// Dates are calendar dates without a time of day.
@immutable
class VehicleDetails {
  const VehicleDetails({
    required this.make,
    required this.model,
    required this.year,
    this.licensePlate,
    this.odometerKm,
    this.fuelType,
    this.insuranceExpiry,
    this.licenseExpiry,
  });

  final String make;
  final String model;
  final int year;
  final String? licensePlate;

  /// Current odometer reading in km. Never negative (GAR-FR-06).
  final int? odometerKm;
  final FuelType? fuelType;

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
      other.licensePlate == licensePlate &&
      other.odometerKm == odometerKm &&
      other.fuelType == fuelType &&
      other.insuranceExpiry == insuranceExpiry &&
      other.licenseExpiry == licenseExpiry;

  @override
  int get hashCode => Object.hash(
    make,
    model,
    year,
    licensePlate,
    odometerKm,
    fuelType,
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
