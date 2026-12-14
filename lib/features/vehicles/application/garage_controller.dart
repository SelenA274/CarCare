import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../shared/data/data_failure.dart';
import '../domain/vehicle.dart';
import '../domain/vehicle_repository.dart';

/// The signed-in user's vehicles, live, for the dashboard (SCR-02), the
/// vehicle list (SCR-03) and the details screen (SCR-05).
///
/// One listener serves every screen. It also holds the dashboard's
/// selected vehicle (GAR-FR-04) and finishes deletions that were
/// interrupted earlier (GAR-FR-09).
class GarageController extends ChangeNotifier {
  GarageController({required this._repository, required this.ownerId});

  final VehicleRepository _repository;
  final String ownerId;

  StreamSubscription<List<Vehicle>>? _subscription;
  List<Vehicle> _vehicles = const [];
  bool _isLoading = true;
  DataFailure? _failure;
  String? _selectedId;
  bool _isDisposed = false;

  /// Whether the first result since [start] has been handled.
  bool _hasFirstResult = false;

  /// True until the first result (or error) arrives.
  bool get isLoading => _isLoading;

  /// The last loading failure, or `null`. Data already shown stays.
  DataFailure? get failure => _failure;

  bool get hasLoaded => !_isLoading && _failure == null;

  /// Active vehicles, oldest first (Active tab, dashboard selector).
  List<Vehicle> get activeVehicles => [
    for (final v in _vehicles)
      if (v.isActive) v,
  ];

  /// Archived vehicles, oldest first (Archive tab).
  List<Vehicle> get archivedVehicles => [
    for (final v in _vehicles)
      if (v.isArchived) v,
  ];

  /// An active or archived vehicle by id. A vehicle being deleted, or one
  /// that no longer exists, returns `null`.
  Vehicle? vehicleById(String id) {
    for (final v in _vehicles) {
      if (v.id == id && v.status != VehicleStatus.deleted) return v;
    }
    return null;
  }

  /// The dashboard's vehicle: the one the user selected while it is still
  /// active, otherwise the first active vehicle; `null` when there is none.
  Vehicle? get selectedVehicle {
    final active = activeVehicles;
    if (active.isEmpty) return null;
    return active.firstWhere(
      (v) => v.id == _selectedId,
      orElse: () => active.first,
    );
  }

  /// Selects an active vehicle for the dashboard (GAR-FR-04).
  void select(String vehicleId) {
    if (_selectedId == vehicleId) return;
    _selectedId = vehicleId;
    _notify();
  }

  /// Starts listening. Calling it again restarts the listener (retry).
  void start() {
    _subscription?.cancel();
    _isLoading = true;
    _failure = null;
    _hasFirstResult = false;
    _notify();
    _subscription = _repository
        .watchVehicles(ownerId)
        .listen(_onVehicles, onError: _onError);
  }

  /// Retries after a loading failure.
  void retry() => start();

  void _onVehicles(List<Vehicle> vehicles) {
    _vehicles = List.unmodifiable(vehicles);
    _isLoading = false;
    _failure = null;
    if (!_hasFirstResult) {
      _hasFirstResult = true;
      _resumeInterruptedDeletions();
    }
    _notify();
  }

  void _onError(Object error) {
    _isLoading = false;
    _failure = error is DataException ? error.failure : DataFailure.unknown;
    _notify();
  }

  /// A vehicle that is already marked as deleted when the vehicles are
  /// first loaded belongs to a deletion that stopped part-way earlier. The
  /// owner already confirmed it, so it is completed in the background; on
  /// failure it is tried again at the next start.
  ///
  /// Only the first result is checked: a vehicle that becomes "deleted"
  /// later is being deleted right now (by this screen or another device),
  /// and a second, concurrent deletion would only compete with it.
  void _resumeInterruptedDeletions() {
    for (final v in _vehicles) {
      if (v.status != VehicleStatus.deleted) continue;
      unawaited(
        _repository
            .deleteVehicle(ownerId: ownerId, vehicleId: v.id)
            .catchError((Object _) {}),
      );
    }
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
