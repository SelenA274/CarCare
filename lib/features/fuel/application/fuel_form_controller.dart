import 'package:flutter/foundation.dart';

import '../../../shared/data/data_failure.dart';
import '../domain/charging_repository.dart';
import '../domain/fuel_record.dart';
import '../domain/fuel_repository.dart';
import '../domain/odometer_history.dart';
import 'odometer_history_watcher.dart';

/// Result of a save attempt of the refuelling form.
sealed class FuelSaveOutcome {
  const FuelSaveOutcome();
}

/// Saved and confirmed by the server.
class FuelSaved extends FuelSaveOutcome {
  const FuelSaved();
}

/// Not saved: the odometer is lower than [previous]. The user must
/// correct it or confirm explicitly (FUEL-FR-03).
class FuelNeedsDecreaseConfirmation extends FuelSaveOutcome {
  const FuelNeedsDecreaseConfirmation(this.previous);
  final OdometerEntry previous;
}

/// Ignored: a save is already running (double tap).
class FuelSaveIgnored extends FuelSaveOutcome {
  const FuelSaveIgnored();
}

/// Not saved; [failure] explains why. The form keeps its values.
class FuelSaveFailed extends FuelSaveOutcome {
  const FuelSaveFailed(this.failure);
  final DataFailure failure;
}

/// State and actions of the refuelling form (FUEL-FR-01 … 03, FUEL-FR-10).
///
/// Follows the vehicle's refuels and charges, so the odometer is always
/// checked against the current history, also when the form is opened from
/// the dashboard. The record id is chosen once (no duplicates on retry).
class FuelFormController extends ChangeNotifier {
  FuelFormController({
    required this._repository,
    required ChargingRepository charging,
    required this.ownerId,
    required this.vehicleId,
    this.existing,
  }) : recordId = existing?.id ?? _repository.newRecordId(ownerId, vehicleId),
       _history = OdometerHistoryWatcher(
         fuel: _repository,
         charging: charging,
         ownerId: ownerId,
         vehicleId: vehicleId,
       );

  final FuelRepository _repository;
  final String ownerId;
  final String vehicleId;

  /// The refuel being edited, or `null` when adding.
  final FuelRecord? existing;
  final String recordId;

  final OdometerHistoryWatcher _history;

  bool _isSaving = false;
  DataFailure? _saveFailure;
  bool _isDisposed = false;

  bool get isEditing => existing != null;
  bool get isSaving => _isSaving;
  DataFailure? get saveFailure => _saveFailure;

  /// Saves [details]. A lower odometer than the previous refuel or charge
  /// is saved only with [confirmDecrease]; it is then excluded from
  /// consumption.
  Future<FuelSaveOutcome> save(
    FuelDetails details, {
    bool confirmDecrease = false,
  }) async {
    if (_isSaving) return const FuelSaveIgnored();
    _isSaving = true;
    _saveFailure = null;
    _notify();
    try {
      // The odometer cannot be checked without the history; never save
      // unchecked data. A loading failure is reported like a save one.
      await _history.ensureLoaded();
      final previous = OdometerHistory.decreaseAtRefuel(
        _history.refuels.where((r) => r.id != recordId),
        _history.charges,
        refueledAt: details.refueledAt,
        odometerKm: details.odometerKm,
      );
      if (previous != null && !confirmDecrease) {
        return FuelNeedsDecreaseConfirmation(previous);
      }
      await _repository.saveRecord(
        ownerId: ownerId,
        vehicleId: vehicleId,
        recordId: recordId,
        isNew: existing == null,
        details: details.copyWith(odometerDecreaseConfirmed: previous != null),
      );
      return const FuelSaved();
    } on DataException catch (e) {
      _saveFailure = e.failure;
      return FuelSaveFailed(e.failure);
    } catch (_) {
      _saveFailure = DataFailure.unknown;
      return const FuelSaveFailed(DataFailure.unknown);
    } finally {
      _isSaving = false;
      _notify();
    }
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _history.dispose();
    super.dispose();
  }
}
