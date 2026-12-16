import 'vehicle.dart';

/// Stores the vehicles of the signed-in user (F1 My Garage).
///
/// Every write completes only after the server has confirmed it; nothing is
/// queued for later (no offline mode, GAR-NFR-05 / GAR-NFR-07). Failures are
/// thrown as `DataException`, and the stream reports them as errors.
abstract interface class VehicleRepository {
  /// All vehicles of [ownerId] in every state, oldest first, updated live.
  /// Vehicles created on another device appear here too (GAR-FR-12).
  Stream<List<Vehicle>> watchVehicles(String ownerId);

  /// All vehicles of [ownerId] in every state (including vehicles marked
  /// as deleted), read from the server, never from a local cache. Throws a
  /// `DataException` when the server cannot confirm the list, so a caller
  /// never acts on an incomplete or outdated list (account deletion,
  /// clean-up of unsaved uploads).
  Future<List<Vehicle>> fetchVehicles(String ownerId);

  /// A new, unique vehicle id. The form keeps it for every retry of the
  /// same creation, so repeated attempts never create a second vehicle
  /// (GAR-NFR-05).
  String newVehicleId(String ownerId);

  /// Creates the vehicle [vehicleId] as active. Calling it again with the
  /// same id after an uncertain failure saves the same vehicle instead of
  /// creating another one.
  Future<void> saveNewVehicle({
    required String ownerId,
    required String vehicleId,
    required VehicleDetails details,
    String? imagePath,
  });

  /// Replaces the details of an active vehicle (GAR-FR-06, GAR-AC-12).
  /// Fails with `notAllowedInCurrentState` for an archived vehicle.
  Future<void> updateVehicle({
    required String ownerId,
    required String vehicleId,
    required VehicleDetails details,
    String? imagePath,
  });

  /// Manual odometer update of an active vehicle (GAR-FR-06).
  Future<void> updateOdometer({
    required String ownerId,
    required String vehicleId,
    required int odometerKm,
  });

  /// Moves an active vehicle to the archive (GAR-FR-08). Its history is
  /// kept. Archiving an archived vehicle again succeeds without changes.
  Future<void> archiveVehicle({
    required String ownerId,
    required String vehicleId,
  });

  /// Permanently deletes the vehicle with its files and sub-data
  /// (GAR-FR-09). Completes only when everything is gone.
  ///
  /// Safe to call again after a partial failure: the vehicle is first
  /// marked as deleted (hidden everywhere) and every later step can be
  /// repeated. Succeeds when the vehicle no longer exists.
  Future<void> deleteVehicle({
    required String ownerId,
    required String vehicleId,
  });
}
