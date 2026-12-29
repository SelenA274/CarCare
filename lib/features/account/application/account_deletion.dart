import 'package:flutter/foundation.dart';

import '../../../shared/data/data_failure.dart';
import '../../auth/domain/auth_failure.dart';
import '../../auth/domain/auth_repository.dart';
import '../../find_my_car/application/parking_account_cleanup.dart';
import '../../reminders/application/reminder_notifier.dart';
import '../../vehicles/domain/vehicle_repository.dart';

/// The user's own record outside the vehicles (`users/{uid}`: the invoice
/// AI consent).
abstract interface class UserRecordStore {
  /// Deletes the record. Succeeds when it does not exist.
  ///
  /// Throws a [DataException] on failure.
  Future<void> delete(String ownerId);
}

/// Why an account deletion did not complete.
enum AccountDeletionFailure {
  /// The password was wrong: nothing was deleted.
  wrongPassword,

  /// No connection: the account still exists; part of the data may be
  /// deleted. Repeating the deletion completes it.
  network,

  /// Any other failure: the account still exists; part of the data may be
  /// deleted. Repeating the deletion completes it.
  failed,
}

/// Deletes all data of an account, then the account (PRD FR-005).
///
/// Order: the password is confirmed first (a wrong password deletes
/// nothing); then Find My Car's session stops ([parking]), the user
/// record, every vehicle with its records, reminders and files (Firestore
/// and Supabase, through [VehicleRepository.deleteVehicle]), the parking
/// spot with its reminder and this device's marker (FMC-FR-15; not under a
/// vehicle, so deleting vehicles never removes it), the device's
/// notifications, and the account last. Success is reported only when
/// every step completed; a failure leaves the account in place, Find My
/// Car's session works again, and every step can be repeated.
class AccountDeletionController extends ChangeNotifier {
  AccountDeletionController({
    required this.auth,
    required this.vehicles,
    required this.userRecord,
    this.notifications,
    this.parking,
  });

  final AuthRepository auth;
  final VehicleRepository vehicles;
  final UserRecordStore userRecord;
  final ReminderNotifier? notifications;

  /// Find My Car's data; `null` when this build has none.
  final ParkingAccountCleanup? parking;

  bool _isDeleting = false;
  AccountDeletionFailure? _failure;
  bool _isDisposed = false;

  bool get isDeleting => _isDeleting;
  AccountDeletionFailure? get failure => _failure;

  /// Returns `true` only when the data and the account were deleted.
  /// Calls made while a deletion is running are ignored.
  Future<bool> delete({
    required String ownerId,
    required String password,
  }) async {
    if (_isDeleting) return false;
    _isDeleting = true;
    _failure = null;
    _notify();
    var suspended = false;
    var deleted = false;
    try {
      await auth.reauthenticate(password: password);
      // Nothing of this session writes the spot or schedules its reminder
      // from now on (FMC-FR-15).
      suspended = true;
      await parking?.suspend();
      await userRecord.delete(ownerId);
      // Read from the server: a list from the local cache could be empty
      // or outdated, and the account must never be deleted while its
      // vehicles remain (they could not be deleted afterwards).
      final all = await vehicles.fetchVehicles(ownerId);
      for (final vehicle in all) {
        await vehicles.deleteVehicle(ownerId: ownerId, vehicleId: vehicle.id);
      }
      // Just before the account: the shortest time in which another device
      // could save a new spot that would be left behind.
      await parking?.deleteAll(ownerId);
      await notifications?.cancelAll();
      await auth.deleteAccount();
      deleted = true;
      return true;
    } on AuthException catch (e) {
      _failure = switch (e.failure) {
        AuthFailure.invalidCredentials => AccountDeletionFailure.wrongPassword,
        AuthFailure.network => AccountDeletionFailure.network,
        _ => AccountDeletionFailure.failed,
      };
      return false;
    } on DataException catch (e) {
      _failure = e.failure == DataFailure.network
          ? AccountDeletionFailure.network
          : AccountDeletionFailure.failed;
      return false;
    } catch (_) {
      _failure = AccountDeletionFailure.failed;
      return false;
    } finally {
      if (suspended && !deleted) parking?.resume();
      _isDeleting = false;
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
