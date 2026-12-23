import 'package:flutter/foundation.dart';

import 'charging_record.dart';

/// One consumption result between two consecutive charges (FUEL-FR-17).
@immutable
class ElectricResult {
  const ElectricResult({
    required this.fromRecordId,
    required this.toRecordId,
    required this.date,
    required this.distanceKm,
    required this.usedKwh,
  });

  /// The previous charge (start point).
  final String fromRecordId;

  /// The charge that closes the segment; the result belongs to it.
  final String toRecordId;

  /// Date of [toRecordId].
  final DateTime date;
  final int distanceKm;

  /// Energy used on the way: the battery drop times the capacity.
  final double usedKwh;

  double get kwhPer100Km => usedKwh / distanceKm * 100;
}

/// Trend of the electricity results; only with at least two results
/// (FUEL-FR-07). Lower is better.
@immutable
class ElectricTrend {
  const ElectricTrend({
    required this.latest,
    required this.previous,
    required this.averageKwhPer100Km,
    required this.results,
  });

  final ElectricResult latest;
  final ElectricResult previous;

  /// Total energy ÷ total distance of all results (a weighted average).
  final double averageKwhPer100Km;

  /// Every result, oldest first.
  final List<ElectricResult> results;

  /// Change of the latest result from the previous one, in percent.
  double get changePercent =>
      (latest.kwhPer100Km - previous.kwhPer100Km) / previous.kwhPer100Km * 100;
}

/// Electricity consumption of an electric vehicle in kWh/100 km, computed
/// when read and never stored (FUEL-FR-17/18, FR-040).
///
/// Consumption = (battery % after the previous charge − battery % before
/// this charge) ÷ 100 × battery capacity ÷ the distance between the two
/// charges × 100.
///
/// No result without a previous charge or a battery capacity, with a
/// distance or battery drop that is not positive, or when the odometer went
/// down at either charge (confirmed by the user, or lower than the charge
/// before it).
@immutable
class ElectricConsumption {
  const ElectricConsumption._(this.results);

  factory ElectricConsumption.of(
    Iterable<ChargingRecord> records, {
    required double? batteryCapacityKwh,
  }) {
    if (batteryCapacityKwh == null || batteryCapacityKwh <= 0) {
      return const ElectricConsumption._([]);
    }
    final sorted = [...records]..sort(ChargingRecord.chronological);
    final decreased = decreasedRecordIds(sorted);
    final results = <ElectricResult>[];
    for (var i = 1; i < sorted.length; i++) {
      final from = sorted[i - 1], to = sorted[i];
      if (decreased.contains(from.id) || decreased.contains(to.id)) continue;
      final distance = to.odometerKm - from.odometerKm;
      final drop = from.details.batteryAfter - to.details.batteryBefore;
      if (distance <= 0 || drop <= 0) continue;
      results.add(
        ElectricResult(
          fromRecordId: from.id,
          toRecordId: to.id,
          date: to.date,
          distanceKm: distance,
          usedKwh: drop * batteryCapacityKwh / 100,
        ),
      );
    }
    return ElectricConsumption._(List.unmodifiable(results));
  }

  /// Every valid result, oldest first.
  final List<ElectricResult> results;

  /// The most recent result, or `null` ("not enough data yet").
  ElectricResult? get latest => results.isEmpty ? null : results.last;

  /// Total energy ÷ total distance of all results, or `null` without one.
  double? get averageKwhPer100Km {
    if (results.isEmpty) return null;
    var distance = 0;
    var energy = 0.0;
    for (final r in results) {
      distance += r.distanceKm;
      energy += r.usedKwh;
    }
    return energy / distance * 100;
  }

  /// The trend, or `null` with fewer than two results (FUEL-FR-07).
  ElectricTrend? get trend => results.length < 2
      ? null
      : ElectricTrend(
          latest: results.last,
          previous: results[results.length - 2],
          averageKwhPer100Km: averageKwhPer100Km!,
          results: results,
        );

  /// The result closed by the charge [recordId], if any.
  ElectricResult? resultFor(String recordId) {
    for (final r in results) {
      if (r.toRecordId == recordId) return r;
    }
    return null;
  }

  /// The charges excluded from the calculation because their odometer went
  /// down (shown next to the charge).
  static Set<String> decreasedRecordIds(Iterable<ChargingRecord> records) {
    final sorted = [...records]..sort(ChargingRecord.chronological);
    final ids = <String>{};
    ChargingRecord? previous;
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
