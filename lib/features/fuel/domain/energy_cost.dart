import 'package:flutter/foundation.dart';

import 'charging_record.dart';
import 'fuel_record.dart';
import 'odometer_history.dart';

/// Estimated energy cost of a plug-in hybrid in ₪ per 100 km, from its
/// refuels and charges together (FUEL-FR-19, FR-041). Computed when read
/// and never stored.
///
/// Cost = the costs of every refuel and charge after the first one ÷ the
/// distance from the first to the last × 100. The first record's energy was
/// used before the distance started, so its cost is left out. A record
/// whose odometer went down starts a new range, and only the latest range
/// is shown.
@immutable
class EnergyCost {
  const EnergyCost._({
    required this.from,
    required this.to,
    required this.distanceKm,
    required this.costAgorot,
    required this.recordCount,
  });

  /// `null` ("not enough data yet") with fewer than two records in the
  /// latest range, or without a positive distance.
  static EnergyCost? of(
    Iterable<FuelRecord> refuels,
    Iterable<ChargingRecord> charges,
  ) {
    final all = OdometerHistory.merge(refuels, charges);
    var start = 0;
    for (var i = 1; i < all.length; i++) {
      if (_startsRange(all, i)) start = i;
    }
    final range = all.sublist(start);
    if (range.length < 2) return null;
    final distance = range.last.odometerKm - range.first.odometerKm;
    if (distance <= 0) return null;
    return EnergyCost._(
      from: range.first.date,
      to: range.last.date,
      distanceKm: distance,
      costAgorot: range.skip(1).fold(0, (sum, e) => sum + e.amountAgorot),
      recordCount: range.length,
    );
  }

  static bool _startsRange(List<OdometerEntry> all, int i) =>
      all[i].decreaseConfirmed || all[i].odometerKm < all[i - 1].odometerKm;

  /// The refuels and charges (`fuel/id`, `charging/id`) at which the
  /// odometer went down, so a new range started (shown next to the record).
  static Set<String> rangeStartKeys(
    Iterable<FuelRecord> refuels,
    Iterable<ChargingRecord> charges,
  ) {
    final all = OdometerHistory.merge(refuels, charges);
    return {
      for (var i = 0; i < all.length; i++)
        if (all[i].decreaseConfirmed || (i > 0 && _startsRange(all, i)))
          keyOf(all[i].id, isCharge: all[i].isCharge),
    };
  }

  static String keyOf(String id, {required bool isCharge}) =>
      '${isCharge ? 'charging' : 'fuel'}/$id';

  final DateTime from;
  final DateTime to;
  final int distanceKm;
  final int costAgorot;

  /// Refuels and charges in the range, the first one included.
  final int recordCount;

  /// ₪ per 100 km, in agorot, rounded.
  int get agorotPer100Km => (costAgorot * 100 / distanceKm).round();
}
