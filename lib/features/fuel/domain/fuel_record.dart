import 'package:flutter/foundation.dart';

import '../../../shared/formatting/calendar_date.dart';

/// The user-editable fields of a refuelling (FUEL-FR-01; refuel time,
/// FUEL §9.1).
@immutable
class FuelDetails {
  const FuelDetails({
    required this.refueledAt,
    required this.liters,
    required this.amountAgorot,
    required this.odometerKm,
    this.fullTank = true,
    this.odometerDecreaseConfirmed = false,
  });

  /// Local date and time of the refuelling, to the minute. The time orders
  /// several refuels and charges on one day.
  final DateTime refueledAt;

  /// Calendar date (local midnight), used for the monthly summary.
  DateTime get date => CalendarDate.dateOnly(refueledAt);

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
    refueledAt: refueledAt,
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
      other.refueledAt == refueledAt &&
      other.liters == liters &&
      other.amountAgorot == amountAgorot &&
      other.odometerKm == odometerKm &&
      other.fullTank == fullTank &&
      other.odometerDecreaseConfirmed == odometerDecreaseConfirmed;

  @override
  int get hashCode => Object.hash(
    refueledAt,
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

  DateTime get refueledAt => details.refueledAt;
  DateTime get date => details.date;
  int get odometerKm => details.odometerKm;
  double get liters => details.liters;
  bool get fullTank => details.fullTank;

  /// Chronological order: by date and time; refuels in the same minute by
  /// odometer, then by creation time.
  static int chronological(FuelRecord a, FuelRecord b) {
    final byTime = a.refueledAt.compareTo(b.refueledAt);
    if (byTime != 0) return byTime;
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
