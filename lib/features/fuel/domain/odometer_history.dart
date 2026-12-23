import 'package:flutter/foundation.dart';

import '../../../shared/formatting/calendar_date.dart';

import 'charging_record.dart';
import 'fuel_record.dart';

/// A refuel or a charge, seen as an odometer reading with a cost.
@immutable
class OdometerEntry {
  OdometerEntry.refuel(FuelRecord record)
    : id = record.id,
      isCharge = false,
      at = record.refueledAt,
      odometerKm = record.odometerKm,
      amountAgorot = record.details.amountAgorot,
      decreaseConfirmed = record.details.odometerDecreaseConfirmed;

  OdometerEntry.charge(ChargingRecord record)
    : id = record.id,
      isCharge = true,
      at = record.chargedAt,
      odometerKm = record.odometerKm,
      amountAgorot = record.details.amountAgorot,
      decreaseConfirmed = record.details.odometerDecreaseConfirmed;

  final String id;
  final bool isCharge;

  /// Local date and time of the refuel or charge, to the minute.
  final DateTime at;

  /// Calendar date (local midnight).
  DateTime get date => CalendarDate.dateOnly(at);
  final int odometerKm;
  final int amountAgorot;
  final bool decreaseConfirmed;
}

/// The refuels and charges of one vehicle in one chronological sequence
/// (FUEL-FR-14, FR-19).
abstract final class OdometerHistory {
  /// Refuels and charges, oldest first: by date and time; records in the
  /// same minute by odometer, a refuel before a charge with the same one.
  static List<OdometerEntry> merge(
    Iterable<FuelRecord> refuels,
    Iterable<ChargingRecord> charges,
  ) {
    final f = [...refuels]..sort(FuelRecord.chronological);
    final c = [...charges]..sort(ChargingRecord.chronological);
    final merged = <OdometerEntry>[];
    var i = 0, j = 0;
    while (i < f.length || j < c.length) {
      final takeRefuel =
          j == c.length ||
          (i < f.length &&
              (f[i].refueledAt.isBefore(c[j].chargedAt) ||
                  (f[i].refueledAt.isAtSameMomentAs(c[j].chargedAt) &&
                      f[i].odometerKm <= c[j].odometerKm)));
      merged.add(
        takeRefuel
            ? OdometerEntry.refuel(f[i++])
            : OdometerEntry.charge(c[j++]),
      );
    }
    return merged;
  }

  /// The record before a refuel at [refueledAt] when [odometerKm] is lower
  /// than its odometer, otherwise `null`: the user must correct the reading
  /// or confirm it (FUEL-FR-03). [refuels] and [charges] are the vehicle's
  /// other records.
  static OdometerEntry? decreaseAtRefuel(
    Iterable<FuelRecord> refuels,
    Iterable<ChargingRecord> charges, {
    required DateTime refueledAt,
    required int odometerKm,
  }) => _lowerBefore(refuels, charges, refueledAt, odometerKm);

  /// The same for a charge at [chargedAt] (FUEL-FR-14).
  static OdometerEntry? decreaseAtCharge(
    Iterable<FuelRecord> refuels,
    Iterable<ChargingRecord> charges, {
    required DateTime chargedAt,
    required int odometerKm,
  }) => _lowerBefore(refuels, charges, chargedAt, odometerKm);

  /// Compares with the last record strictly before [at], refuels and charges
  /// of the same day included. A record in the same minute has no known
  /// order and is not compared.
  static OdometerEntry? _lowerBefore(
    Iterable<FuelRecord> refuels,
    Iterable<ChargingRecord> charges,
    DateTime at,
    int odometerKm,
  ) {
    final earlier = merge(
      refuels.where((r) => r.refueledAt.isBefore(at)),
      charges.where((r) => r.chargedAt.isBefore(at)),
    );
    return earlier.isNotEmpty && odometerKm < earlier.last.odometerKm
        ? earlier.last
        : null;
  }
}
