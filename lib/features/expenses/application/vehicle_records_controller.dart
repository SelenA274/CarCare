import 'package:flutter/foundation.dart';

import '../../../shared/application/live_list.dart';
import '../../../shared/data/data_failure.dart';
import '../../fuel/domain/charging_record.dart';
import '../../fuel/domain/electric_consumption.dart';
import '../../fuel/domain/energy_cost.dart';
import '../../fuel/domain/fuel_consumption.dart';
import '../../fuel/domain/fuel_record.dart';
import '../../maintenance/domain/maintenance_record.dart';
import '../../vehicles/application/garage_services.dart';
import '../domain/cost_ledger.dart';
import '../domain/expense.dart';

/// Which of a vehicle's record collections a screen follows.
enum VehicleRecordKind { maintenance, fuel, charging, expenses }

/// The live records of ONE vehicle: maintenance, refuels, charges and
/// expenses, with the combined cost ledger (EXP-FR-07), fuel and
/// electricity consumption and the energy cost (FUEL-FR-04 … 07, 17 … 19)
/// computed from them.
///
/// Each collection is followed with its own listener, so a record created,
/// edited or deleted anywhere updates every screen and the monthly summary
/// at once (no stored totals that could go stale).
class VehicleRecordsController extends ChangeNotifier {
  VehicleRecordsController({
    required GarageServices services,
    required this.ownerId,
    required this.vehicleId,
    this._kinds = const {
      VehicleRecordKind.maintenance,
      VehicleRecordKind.fuel,
      VehicleRecordKind.charging,
      VehicleRecordKind.expenses,
    },
  }) {
    maintenance = LiveList(
      () => services.maintenance.watchRecords(ownerId, vehicleId),
    );
    fuel = LiveList(() => services.fuel.watchRecords(ownerId, vehicleId));
    charging = LiveList(
      () => services.charging.watchRecords(ownerId, vehicleId),
    );
    expenses = LiveList(
      () => services.expenses.watchExpenses(ownerId, vehicleId),
    );
    for (final list in _lists) {
      list
        ..addListener(_onChange)
        ..start();
    }
  }

  final String ownerId;
  final String vehicleId;
  final Set<VehicleRecordKind> _kinds;

  late final LiveList<MaintenanceRecord> maintenance;
  late final LiveList<FuelRecord> fuel;
  late final LiveList<ChargingRecord> charging;
  late final LiveList<Expense> expenses;

  CostLedger? _ledger;
  FuelConsumption? _consumption;
  bool _isDisposed = false;

  Iterable<LiveList<Object?>> get _lists => [
    if (_kinds.contains(VehicleRecordKind.maintenance)) maintenance,
    if (_kinds.contains(VehicleRecordKind.fuel)) fuel,
    if (_kinds.contains(VehicleRecordKind.charging)) charging,
    if (_kinds.contains(VehicleRecordKind.expenses)) expenses,
  ];

  /// True until every followed collection has loaded once.
  bool get isLoading => _lists.any((l) => !l.hasData && l.failure == null);

  /// The first loading failure, or `null`.
  DataFailure? get failure {
    for (final l in _lists) {
      if (l.failure != null) return l.failure;
    }
    return null;
  }

  bool get hasLoaded => !isLoading && failure == null;

  /// Every cost of the vehicle from the four sources, without duplicates.
  CostLedger get ledger => _ledger ??= CostLedger.of(
    expenses: expenses.items,
    fuel: fuel.items,
    charging: charging.items,
    maintenance: maintenance.items,
  );

  FuelConsumption get consumption =>
      _consumption ??= FuelConsumption.of(fuel.items);

  /// The electricity consumption with the vehicle's current battery
  /// capacity (FUEL-FR-17).
  ElectricConsumption electricConsumption(double? batteryCapacityKwh) =>
      ElectricConsumption.of(
        charging.items,
        batteryCapacityKwh: batteryCapacityKwh,
      );

  /// The estimated energy cost of a plug-in hybrid (FUEL-FR-19).
  EnergyCost? get energyCost => EnergyCost.of(fuel.items, charging.items);

  /// Maintenance records, newest first (MNT-FR-05).
  List<MaintenanceRecord> get maintenanceNewestFirst =>
      [...maintenance.items]..sort(MaintenanceRecord.newestFirst);

  /// Refuels, newest first.
  List<FuelRecord> get fuelNewestFirst =>
      [...fuel.items]..sort((a, b) => FuelRecord.chronological(b, a));

  /// Charges, newest first.
  List<ChargingRecord> get chargesNewestFirst =>
      [...charging.items]..sort((a, b) => ChargingRecord.chronological(b, a));

  void retry() {
    for (final l in _lists) {
      if (l.failure != null) l.retry();
    }
  }

  void _onChange() {
    _ledger = null;
    _consumption = null;
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    for (final l in [maintenance, fuel, charging, expenses]) {
      l
        ..removeListener(_onChange)
        ..dispose();
    }
    super.dispose();
  }
}
