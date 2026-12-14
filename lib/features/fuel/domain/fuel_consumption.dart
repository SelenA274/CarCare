import 'package:flutter/foundation.dart';

import 'fuel_record.dart';

/// One consumption result between two consecutive full refuels
/// (FUEL-FR-04).
@immutable
class ConsumptionResult {
  const ConsumptionResult({
    required this.fromRecordId,
    required this.toRecordId,
    required this.date,
    required this.distanceKm,
    required this.liters,
  });

  /// The previous full refuel (start point).
  final String fromRecordId;

  /// The full refuel that closes the segment; the result belongs to it.
  final String toRecordId;

  /// Date of [toRecordId].
  final DateTime date;
  final int distanceKm;

  /// Litres of every refuel after the previous full one, partial ones
  /// included, up to and including [toRecordId].
  final double liters;

  double get kmPerLiter => distanceKm / liters;
}

/// Trend of the consumption results; only with at least two results
/// (FUEL-FR-07).
@immutable
class ConsumptionTrend {
  const ConsumptionTrend({
    required this.latest,
    required this.previous,
    required this.averageKmPerLiter,
    required this.results,
  });

  final ConsumptionResult latest;
  final ConsumptionResult previous;

  /// Total distance ÷ total litres of all results (a weighted average).
  final double averageKmPerLiter;

  /// Every result, oldest first.
  final List<ConsumptionResult> results;

  /// Change of the latest result from the previous one, in percent.
  double get changePercent =>
      (latest.kmPerLiter - previous.kmPerLiter) / previous.kmPerLiter * 100;
}

/// Fuel consumption in km/L, computed when read and never stored
/// (FUEL §3.3).
///
/// Rules (FUEL-FR-03 … 07):
/// * Consumption = (odometer at this full refuel − odometer at the previous
///   full refuel) ÷ the litres of every refuel after the previous full
///   one, including partial refuels and this one.
/// * A partial refuel is never a calculation point, but its litres count.
/// * No result without a previous full refuel, with a distance or litres
///   that are not positive, or when the segment contains a refuel whose
///   odometer went down (confirmed by the user, or lower than the refuel
///   before it). Such a refuel is never used as a calculation point.
/// * Partial refuels before the first full refuel cannot be attributed to
///   any distance and are ignored.
@immutable
class FuelConsumption {
  const FuelConsumption._(this.results);

  factory FuelConsumption.of(Iterable<FuelRecord> records) {
    final sorted = [...records]..sort(FuelRecord.chronological);
    final results = <ConsumptionResult>[];

    FuelRecord? lastFull;
    FuelRecord? previous;
    var liters = 0.0;
    var segmentValid = true;

    for (final record in sorted) {
      final decreased =
          record.details.odometerDecreaseConfirmed ||
          (previous != null && record.odometerKm < previous.odometerKm);
      previous = record;

      if (lastFull == null) {
        // Waiting for a usable starting point.
        if (record.fullTank && !decreased) {
          lastFull = record;
          liters = 0;
          segmentValid = true;
        }
        continue;
      }

      liters += record.liters;
      if (decreased) segmentValid = false;
      if (!record.fullTank) continue;

      final distance = record.odometerKm - lastFull.odometerKm;
      if (segmentValid && distance > 0 && liters > 0) {
        results.add(
          ConsumptionResult(
            fromRecordId: lastFull.id,
            toRecordId: record.id,
            date: record.date,
            distanceKm: distance,
            liters: liters,
          ),
        );
      }
      // This full refuel starts the next segment, unless its own odometer
      // is unreliable; then the next valid full refuel starts it.
      lastFull = decreased ? null : record;
      liters = 0;
      segmentValid = true;
    }
    return FuelConsumption._(List.unmodifiable(results));
  }

  /// Every valid result, oldest first.
  final List<ConsumptionResult> results;

  /// The most recent result, or `null` ("not enough data yet",
  /// FUEL-FR-06).
  ConsumptionResult? get latest => results.isEmpty ? null : results.last;

  /// The trend, or `null` with fewer than two results (FUEL-FR-07).
  ConsumptionTrend? get trend {
    if (results.length < 2) return null;
    var distance = 0;
    var liters = 0.0;
    for (final r in results) {
      distance += r.distanceKm;
      liters += r.liters;
    }
    return ConsumptionTrend(
      latest: results.last,
      previous: results[results.length - 2],
      averageKmPerLiter: distance / liters,
      results: results,
    );
  }

  /// The result closed by the refuel [recordId], if any.
  ConsumptionResult? resultFor(String recordId) {
    for (final r in results) {
      if (r.toRecordId == recordId) return r;
    }
    return null;
  }

  /// Whether [recordId] is excluded from the calculation because its
  /// odometer went down (shown next to the refuel).
  static Set<String> decreasedRecordIds(Iterable<FuelRecord> records) {
    final sorted = [...records]..sort(FuelRecord.chronological);
    final ids = <String>{};
    FuelRecord? previous;
    for (final r in sorted) {
      if (r.details.odometerDecreaseConfirmed ||
          (previous != null && r.odometerKm < previous.odometerKm)) {
        ids.add(r.id);
      }
      previous = r;
    }
    return ids;
  }
}
