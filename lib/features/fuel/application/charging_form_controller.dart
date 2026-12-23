import 'package:flutter/foundation.dart';

import '../../../shared/data/data_failure.dart';
import '../../account/domain/user_settings_repository.dart';
import '../domain/charging_record.dart';
import '../domain/charging_repository.dart';
import '../domain/fuel_repository.dart';
import '../domain/odometer_history.dart';
import 'odometer_history_watcher.dart';

/// Result of a save attempt of the charging form.
sealed class ChargingSaveOutcome {
  const ChargingSaveOutcome();
}

/// Saved and confirmed by the server.
class ChargingSaved extends ChargingSaveOutcome {
  const ChargingSaved();
}

/// Not saved: the odometer is lower than at [previous]. The user must
/// correct it or confirm explicitly (FUEL-FR-14).
class ChargingNeedsDecreaseConfirmation extends ChargingSaveOutcome {
  const ChargingNeedsDecreaseConfirmation(this.previous);
  final OdometerEntry previous;
}

/// Ignored: a save is already running (double tap).
class ChargingSaveIgnored extends ChargingSaveOutcome {
  const ChargingSaveIgnored();
}

/// Not saved; [failure] explains why. The form keeps its values.
class ChargingSaveFailed extends ChargingSaveOutcome {
  const ChargingSaveFailed(this.failure);
  final DataFailure failure;
}

/// The account's home tariff, as the charging form knows it.
enum HomeTariffStatus { loading, loaded, failed }

/// State and actions of the charging form (FUEL-FR-12 … 16, FUEL-FR-10):
/// the home tariff, the odometer check and saving. The record id is chosen
/// once (no duplicates on retry).
class ChargingFormController extends ChangeNotifier {
  ChargingFormController({
    required this._repository,
    required FuelRepository fuel,
    required this._settings,
    required this.ownerId,
    required this.vehicleId,
    this.existing,
  }) : recordId = existing?.id ?? _repository.newRecordId(ownerId, vehicleId),
       _history = OdometerHistoryWatcher(
         fuel: fuel,
         charging: _repository,
         ownerId: ownerId,
         vehicleId: vehicleId,
       ) {
    loadTariff();
  }

  final ChargingRepository _repository;
  final UserSettingsRepository _settings;
  final OdometerHistoryWatcher _history;
  final String ownerId;
  final String vehicleId;

  /// The charge being edited, or `null` when adding.
  final ChargingRecord? existing;
  final String recordId;

  HomeTariffStatus _tariffStatus = HomeTariffStatus.loading;
  int? _accountTariff;
  bool _isSaving = false;
  DataFailure? _saveFailure;
  bool _isDisposed = false;

  bool get isEditing => existing != null;
  bool get isSaving => _isSaving;
  DataFailure? get saveFailure => _saveFailure;

  /// A failed load is not the same as "no tariff set".
  HomeTariffStatus get tariffStatus => _tariffStatus;

  /// The tariff a home charge is calculated with: the one stored in the
  /// edited record, so correcting an old charge never applies today's
  /// price (FUEL-AC-21), otherwise the account's. `null` when none is set.
  int? get tariff => existing?.details.tariffPerKwh ?? _accountTariff;

  /// Loads the account's tariff; also used to try again.
  Future<void> loadTariff() async {
    _tariffStatus = HomeTariffStatus.loading;
    _notify();
    try {
      _accountTariff = await _settings.fetchHomeTariff(ownerId);
      _tariffStatus = HomeTariffStatus.loaded;
    } catch (_) {
      _tariffStatus = HomeTariffStatus.failed;
    }
    _notify();
  }

  /// The tariff was just set from the form.
  void tariffSaved(int? tariff) {
    _accountTariff = tariff;
    _tariffStatus = HomeTariffStatus.loaded;
    _notify();
  }

  /// Saves [details]. An odometer lower than at the previous refuel or
  /// charge is saved only with [confirmDecrease]; the charge is then
  /// excluded from consumption.
  Future<ChargingSaveOutcome> save(
    ChargingDetails details, {
    bool confirmDecrease = false,
  }) async {
    if (_isSaving) return const ChargingSaveIgnored();
    _isSaving = true;
    _saveFailure = null;
    _notify();
    try {
      await _history.ensureLoaded();
      final previous = OdometerHistory.decreaseAtCharge(
        _history.refuels,
        _history.charges.where((r) => r.id != recordId),
        chargedAt: details.chargedAt,
        odometerKm: details.odometerKm,
      );
      if (previous != null && !confirmDecrease) {
        return ChargingNeedsDecreaseConfirmation(previous);
      }
      await _repository.saveRecord(
        ownerId: ownerId,
        vehicleId: vehicleId,
        recordId: recordId,
        isNew: existing == null,
        details: details.copyWith(odometerDecreaseConfirmed: previous != null),
      );
      return const ChargingSaved();
    } on DataException catch (e) {
      _saveFailure = e.failure;
      return ChargingSaveFailed(e.failure);
    } catch (_) {
      _saveFailure = DataFailure.unknown;
      return const ChargingSaveFailed(DataFailure.unknown);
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
