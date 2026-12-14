import 'package:flutter/foundation.dart';

import '../../../shared/data/data_failure.dart';
import '../domain/vehicle_repository.dart';

/// Vehicle actions offered by SCR-03 and SCR-05.
enum VehicleAction { archive, delete, updateOdometer }

/// Runs archive (GAR-FR-08), permanent deletion (GAR-FR-09) and the manual
/// odometer update (GAR-FR-06) for one vehicle at a time.
///
/// Each method returns `true` only after the server confirmed the whole
/// operation. While one runs, further calls are ignored.
class VehicleActionsController extends ChangeNotifier {
  VehicleActionsController({required this._repository, required this.ownerId});

  final VehicleRepository _repository;
  final String ownerId;

  VehicleAction? _running;
  DataFailure? _failure;
  bool _isDisposed = false;

  /// The action in progress, or `null`.
  VehicleAction? get running => _running;
  bool get isBusy => _running != null;

  /// The failure of the last action, or `null`.
  DataFailure? get failure => _failure;

  Future<bool> archive(String vehicleId) => _perform(
    VehicleAction.archive,
    () => _repository.archiveVehicle(ownerId: ownerId, vehicleId: vehicleId),
  );

  /// Deletes permanently. Call only after the user confirmed (GAR-AC-08).
  /// After a failure the vehicle stays hidden and the call can be repeated;
  /// it is also completed automatically at the next start.
  Future<bool> delete(String vehicleId) => _perform(
    VehicleAction.delete,
    () => _repository.deleteVehicle(ownerId: ownerId, vehicleId: vehicleId),
  );

  Future<bool> updateOdometer(String vehicleId, int odometerKm) => _perform(
    VehicleAction.updateOdometer,
    () => _repository.updateOdometer(
      ownerId: ownerId,
      vehicleId: vehicleId,
      odometerKm: odometerKm,
    ),
  );

  void clearFailure() {
    if (_failure == null) return;
    _failure = null;
    _notify();
  }

  Future<bool> _perform(
    VehicleAction action,
    Future<void> Function() operation,
  ) async {
    if (_running != null) return false;
    _running = action;
    _failure = null;
    _notify();
    try {
      await operation();
      return true;
    } on DataException catch (e) {
      _failure = e.failure;
      return false;
    } catch (_) {
      _failure = DataFailure.unknown;
      return false;
    } finally {
      _running = null;
      _notify();
    }
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
