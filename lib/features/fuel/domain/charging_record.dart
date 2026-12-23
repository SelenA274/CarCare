import 'package:flutter/foundation.dart';

import '../../../shared/formatting/calendar_date.dart';

/// Where the vehicle was charged (FUEL-FR-12).
enum ChargingLocation { home, publicStation, other }

/// The user-editable fields of a charge (FUEL-FR-12, FR-038).
@immutable
class ChargingDetails {
  const ChargingDetails({
    required this.chargedAt,
    required this.energyKwh,
    required this.location,
    required this.amountAgorot,
    required this.odometerKm,
    required this.batteryBefore,
    required this.batteryAfter,
    this.tariffPerKwh,
    this.odometerDecreaseConfirmed = false,
  });

  /// Local date and time of the charge, to the minute. The time orders
  /// several charges on one day.
  final DateTime chargedAt;

  /// Energy charged in kWh; positive, at most 2 decimals.
  final double energyKwh;
  final ChargingLocation location;

  /// Cost in agorot (₪ × 100); 0 for free charging (FUEL-FR-16). Stored, so
  /// a later tariff change never changes it (FUEL-AC-21).
  final int amountAgorot;

  /// The home tariff the cost was calculated with, in 1/10,000 ₪ per kWh,
  /// or `null` when the user entered the amount.
  final int? tariffPerKwh;

  /// Odometer reading at the charge, in km.
  final int odometerKm;

  /// Battery level in whole percent, 0–100; [batteryAfter] is higher.
  final int batteryBefore;
  final int batteryAfter;

  /// The user confirmed an odometer lower than the previous refuel or
  /// charge. Such a charge is never used for consumption (FUEL-FR-14).
  final bool odometerDecreaseConfirmed;

  /// Calendar date (local midnight), used for the monthly summary.
  DateTime get date => CalendarDate.dateOnly(chargedAt);

  ChargingDetails copyWith({bool? odometerDecreaseConfirmed}) =>
      ChargingDetails(
        chargedAt: chargedAt,
        energyKwh: energyKwh,
        location: location,
        amountAgorot: amountAgorot,
        tariffPerKwh: tariffPerKwh,
        odometerKm: odometerKm,
        batteryBefore: batteryBefore,
        batteryAfter: batteryAfter,
        odometerDecreaseConfirmed:
            odometerDecreaseConfirmed ?? this.odometerDecreaseConfirmed,
      );

  @override
  bool operator ==(Object other) =>
      other is ChargingDetails &&
      other.chargedAt == chargedAt &&
      other.energyKwh == energyKwh &&
      other.location == location &&
      other.amountAgorot == amountAgorot &&
      other.tariffPerKwh == tariffPerKwh &&
      other.odometerKm == odometerKm &&
      other.batteryBefore == batteryBefore &&
      other.batteryAfter == batteryAfter &&
      other.odometerDecreaseConfirmed == odometerDecreaseConfirmed;

  @override
  int get hashCode => Object.hash(
    chargedAt,
    energyKwh,
    location,
    amountAgorot,
    tariffPerKwh,
    odometerKm,
    batteryBefore,
    batteryAfter,
    odometerDecreaseConfirmed,
  );
}

/// A charge of an electric or plug-in hybrid vehicle (ChargingRecord,
/// master PRD §11).
@immutable
class ChargingRecord {
  const ChargingRecord({
    required this.id,
    required this.vehicleId,
    required this.details,
    this.createdAt,
  });

  final String id;
  final String vehicleId;
  final ChargingDetails details;
  final DateTime? createdAt;

  DateTime get chargedAt => details.chargedAt;
  DateTime get date => details.date;
  int get odometerKm => details.odometerKm;

  /// Chronological order: by date and time; charges in the same minute by
  /// odometer, then by creation time.
  static int chronological(ChargingRecord a, ChargingRecord b) {
    final byTime = a.chargedAt.compareTo(b.chargedAt);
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
      other is ChargingRecord &&
      other.id == id &&
      other.vehicleId == vehicleId &&
      other.details == details &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(id, vehicleId, details, createdAt);
}
