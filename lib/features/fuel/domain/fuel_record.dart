import 'package:flutter/foundation.dart';

/// The user-editable fields of a refuelling (FUEL-FR-01).
@immutable
class FuelDetails {
  const FuelDetails({
    required this.date,
    required this.liters,
    required this.amountAgorot,
    required this.odometerKm,
    this.fullTank = true,
    this.odometerDecreaseConfirmed = false,
  });

  /// Calendar date of the refuelling (local midnight).
  final DateTime date;

  /// Litres filled; positive, at most 2 decimals.
  final double liters;

  /// Amount paid in agorot (₪ × 100); positive.
  final int amountAgorot;

  /// Odometer reading at the refuelling, in km.
  final int odometerKm;

  /// "Full tank" (default on). Only full refuels are calculation points
  /// (FUEL-FR-04/05).
  final bool fullTank;

  /// The user confirmed an odometer lower than the previous refuel or
  /// charge.
  /// Such a refuelling is never used for consumption (FUEL-FR-03).
  final bool odometerDecreaseConfirmed;

  FuelDetails copyWith({bool? odometerDecreaseConfirmed}) => FuelDetails(
    date: date,
    liters: liters,
    amountAgorot: amountAgorot,
    odometerKm: odometerKm,
    fullTank: fullTank,
    odometerDecreaseConfirmed:
        odometerDecreaseConfirmed ?? this.odometerDecreaseConfirmed,
  );

  @override
  bool operator ==(Object other) =>
      other is FuelDetails &&
      other.date == date &&
      other.liters == liters &&
      other.amountAgorot == amountAgorot &&
      other.odometerKm == odometerKm &&
      other.fullTank == fullTank &&
      other.odometerDecreaseConfirmed == odometerDecreaseConfirmed;

  @override
  int get hashCode => Object.hash(
    date,
    liters,
    amountAgorot,
    odometerKm,
    fullTank,
    odometerDecreaseConfirmed,
  );
}

/// A refuelling of one vehicle (FuelRecord, master PRD §11).
@immutable
class FuelRecord {
  const FuelRecord({
    required this.id,
    required this.vehicleId,
    required this.details,
    this.createdAt,
  });

  final String id;
  final String vehicleId;
  final FuelDetails details;
  final DateTime? createdAt;

  DateTime get date => details.date;
  int get odometerKm => details.odometerKm;
  double get liters => details.liters;
  bool get fullTank => details.fullTank;

  /// Chronological order: by date, then by odometer (several refuels on
  /// one day), then by creation time.
  static int chronological(FuelRecord a, FuelRecord b) {
    final byDate = a.date.compareTo(b.date);
    if (byDate != 0) return byDate;
    final byOdometer = a.odometerKm.compareTo(b.odometerKm);
    if (byOdometer != 0) return byOdometer;
    final aCreated = a.createdAt, bCreated = b.createdAt;
    if (aCreated == null && bCreated == null) return a.id.compareTo(b.id);
    if (aCreated == null) return 1;
    if (bCreated == null) return -1;
    return aCreated.compareTo(bCreated);
  }

  @override
  bool operator ==(Object other) =>
      other is FuelRecord &&
      other.id == id &&
      other.vehicleId == vehicleId &&
      other.details == details &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(id, vehicleId, details, createdAt);
}
