import '../../../shared/application/live_list.dart';
import '../../../shared/data/data_failure.dart';
import '../domain/charging_record.dart';
import '../domain/charging_repository.dart';
import '../domain/fuel_record.dart';
import '../domain/fuel_repository.dart';

/// Follows a vehicle's refuels and charges while one of them is entered, so
/// its odometer is always checked against the current history
/// (FUEL-FR-03/14).
class OdometerHistoryWatcher {
  OdometerHistoryWatcher({
    required FuelRepository fuel,
    required ChargingRepository charging,
    required String ownerId,
    required String vehicleId,
  }) : _refuels = LiveList(() => fuel.watchRecords(ownerId, vehicleId)),
       _charges = LiveList(() => charging.watchRecords(ownerId, vehicleId)) {
    _refuels.start();
    _charges.start();
  }

  final LiveList<FuelRecord> _refuels;
  final LiveList<ChargingRecord> _charges;

  List<FuelRecord> get refuels => _refuels.items;
  List<ChargingRecord> get charges => _charges.items;

  /// Waits (bounded) for the first result of both lists; restarts a failed
  /// one. Throws a [DataException] when the history can't be loaded: the
  /// odometer can't be checked then, and unchecked data is never saved.
  Future<void> ensureLoaded() async {
    final lists = [_refuels, _charges];
    for (final list in lists) {
      if (!list.hasData && list.failure != null) list.retry();
    }
    final deadline = DateTime.now().add(serverConfirmationTimeout);
    while (lists.any((l) => !l.hasData) &&
        lists.every((l) => l.failure == null || l.hasData) &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    for (final list in lists) {
      if (!list.hasData) {
        throw DataException(list.failure ?? DataFailure.network);
      }
    }
  }

  void dispose() {
    _refuels.dispose();
    _charges.dispose();
  }
}
