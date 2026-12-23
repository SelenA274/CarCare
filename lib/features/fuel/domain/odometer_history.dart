import 'package:flutter/foundation.dart';

import 'charging_record.dart';
import 'fuel_record.dart';

/// A refuel or a charge, seen as an odometer reading with a cost.
@immutable
class OdometerEntry {
  OdometerEntry.refuel(FuelRecord record)
    : id = record.id,
      isCharge = false,
      date = record.date,
      odometerKm = record.odometerKm,
      amountAgorot = record.details.amountAgorot,
      decreaseConfirmed = record.details.odometerDecreaseConfirmed;

  OdometerEntry.charge(ChargingRecord record)
    : id = record.id,
      isCharge = true,
      date = record.date,
      odometerKm = record.odometerKm,
      amountAgorot = record.details.amountAgorot,
      decreaseConfirmed = record.details.odometerDecreaseConfirmed;

  final String id;
  final bool isCharge;

  /// Calendar date (local midnight).
  final DateTime date;
  final int odometerKm;
  final int amountAgorot;
  final bool decreaseConfirmed;
}

/// The refuels and charges of one vehicle in one chronological sequence
/// (FUEL-FR-14, FR-19).
abstract final class OdometerHistory {
  /// Refuels and charges, oldest first: by date; on one day the charges by
  /// their time, and the refuels (which have no time) placed among them by
  /// odometer.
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
              (f[i].date.isBefore(c[j].date) ||
                  (f[i].date.isAtSameMomentAs(c[j].date) &&
                      f[i].odometerKm <= c[j].odometerKm)));
      merged.add(
        takeRefuel
            ? OdometerEntry.refuel(f[i++])
            : OdometerEntry.charge(c[j++]),
      );
    }
    return merged;
  }

  /// The record before a refuel on [date] when [odometerKm] is lower than
  /// its odometer, otherwise `null`: the user must correct the reading or
  /// confirm it (FUEL-FR-03). [refuels] and [charges] are the vehicle's
  /// other records.
  ///
  /// A refuel has no time, so records of the same day are not compared:
  /// their order is not known.
  static OdometerEntry? decreaseAtRefuel(
    Iterable<FuelRecord> refuels,
    Iterable<ChargingRecord> charges, {
    required DateTime date,
    required int odometerKm,
  }) => _lower(
    merge(
      refuels.where((r) => r.date.isBefore(date)),
      charges.where((r) => r.date.isBefore(date)),
    ),
    odometerKm,
  );

  /// The same for a charge at [chargedAt] (FUEL-FR-14). Earlier charges of
  /// the same day are compared too.
  static OdometerEntry? decreaseAtCharge(
    Iterable<FuelRecord> refuels,
    Iterable<ChargingRecord> charges, {
    required DateTime chargedAt,
    required int odometerKm,
  }) {
    final day = DateTime(chargedAt.year, chargedAt.month, chargedAt.day);
    return _lower(
      merge(
        refuels.where((r) => r.date.isBefore(day)),
        charges.where((r) => r.chargedAt.isBefore(chargedAt)),
      ),
      odometerKm,
    );
  }

  static OdometerEntry? _lower(List<OdometerEntry> earlier, int odometerKm) =>
      earlier.isNotEmpty && odometerKm < earlier.last.odometerKm
      ? earlier.last
      : null;
}
