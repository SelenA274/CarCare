import 'package:flutter/foundation.dart';

import '../../fuel/domain/charging_record.dart';
import '../../fuel/domain/electric_consumption.dart';
import '../../fuel/domain/energy_cost.dart';
import '../../fuel/domain/fuel_record.dart';
import '../../vehicles/domain/vehicle.dart';

/// Electricity totals of an electric or plug-in hybrid vehicle, computed by
/// the app and sent with a question about the vehicle.
///
/// Totals only (AI-FR-09, NFR-05): never single charges, their time,
/// location or battery level, the home tariff or the battery capacity.
@immutable
class AssistantElectricity {
  const AssistantElectricity._({
    required this.chargeCount,
    required this.totalKwh,
    required this.kwhByMonth,
    this.latestKwhPer100Km,
    this.averageKwhPer100Km,
    this.costPer100KmAgorot,
  });

  /// `null` when the vehicle does not charge or has no charges: nothing is
  /// sent then.
  static AssistantElectricity? of(
    Vehicle vehicle, {
    required List<FuelRecord> refuels,
    required List<ChargingRecord> charges,
  }) {
    final type = vehicle.details.vehicleType;
    if (!type.canCharge || charges.isEmpty) return null;
    // Summed in 1/100 kWh, so the totals are exact.
    var total = 0;
    final byMonth = <String, int>{};
    for (final c in charges) {
      final energy = (c.details.energyKwh * 100).round();
      total += energy;
      final d = c.date;
      final month =
          '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}';
      byMonth[month] = (byMonth[month] ?? 0) + energy;
    }
    final months = byMonth.keys.toList()..sort((a, b) => b.compareTo(a));
    final consumption = type.showsElectricConsumption
        ? ElectricConsumption.of(
            charges,
            batteryCapacityKwh: vehicle.details.batteryCapacityKwh,
          )
        : null;
    return AssistantElectricity._(
      chargeCount: charges.length,
      totalKwh: total / 100,
      kwhByMonth: {
        for (final m in months.take(maxMonths)) m: byMonth[m]! / 100,
      },
      latestKwhPer100Km: consumption?.latest?.kwhPer100Km,
      averageKwhPer100Km: consumption?.averageKwhPer100Km,
      costPer100KmAgorot: type.showsEnergyCost
          ? EnergyCost.of(refuels, charges)?.agorotPer100Km
          : null,
    );
  }

  /// Months listed, the most recent ones.
  static const int maxMonths = 12;

  final int chargeCount;
  final double totalKwh;

  /// 'YYYY-MM' → kWh, newest first.
  final Map<String, double> kwhByMonth;

  /// Electric vehicles only (FR-040).
  final double? latestKwhPer100Km;
  final double? averageKwhPer100Km;

  /// Plug-in hybrids only: refuels and charges together, an estimate
  /// (FR-041).
  final int? costPer100KmAgorot;

  static double _oneDecimal(double value) => (value * 10).round() / 10;

  Map<String, Object> toJson() => {
    'note':
        'Computed by the app from every charge of this vehicle. Use these '
        'values as given; a value that is missing here is not known.',
    'chargeCount': chargeCount,
    'totalKwh': totalKwh,
    'byMonth': [
      for (final MapEntry(:key, :value) in kwhByMonth.entries)
        {'month': key, 'kwh': value},
    ],
    if (latestKwhPer100Km != null)
      'latestKwhPer100Km': _oneDecimal(latestKwhPer100Km!),
    if (averageKwhPer100Km != null)
      'averageKwhPer100Km': _oneDecimal(averageKwhPer100Km!),
    if (costPer100KmAgorot != null)
      'estimatedFuelAndElectricityCostPer100KmILS': costPer100KmAgorot! / 100,
  };
}
