import 'parking_spot.dart';

/// Stores the parking spot of the account (`users/{uid}/parking/current`).
///
/// One spot at most per user (FMC PRD §9.1), independent of vehicles
/// (FMC-FR-15), readable and writable only by its owner (FMC-FR-14).
///
/// Every write completes only after the server confirmed it, within the
/// PRD's 15 s, and fails with a `DataException` otherwise: success is shown
/// only then, and nothing is saved offline or queued for later
/// (FMC-FR-02, FMC-FR-11).
abstract interface class ParkingRepository {
  /// The user's spot, live, from the server only; null when there is none.
  ///
  /// Viewing needs a connection (FMC-FR-11): data read from the device's
  /// cache is never emitted. When the server cannot be reached within 15 s,
  /// at the start or after the connection was lost, the stream reports a
  /// `DataException` (network) and keeps listening, so the spot appears
  /// again once the connection is back.
  Stream<ParkingSpot?> watchSpot(String ownerId);

  /// Saves [spot] as the user's only spot, created or replacing the current
  /// one ("Parked somewhere new", FMC-FR-13). The time saved is the
  /// server's; `spot.savedAt` is ignored. The single document keeps a
  /// double tap to one spot (FMC-FR-02), and the earlier spot stays until
  /// the new one is saved.
  Future<void> saveNewSpot(String ownerId, ParkingSpot spot);

  /// Changes the note, the end time and the reminder of the current spot;
  /// the time saved and the location stay. Fails with `notFound` when the
  /// spot saved at `spot.savedAt` is no longer the current one (found or
  /// replaced on another device), so an edit never changes another spot.
  Future<void> updateSpot(String ownerId, ParkingSpot spot);

  /// Removes the spot ("Found", FMC-FR-12; account deletion, FMC-FR-15).
  /// Nothing is kept as history. Removing a spot that is already gone
  /// succeeds. With [savedAt], only the spot saved then is removed: a newer
  /// spot saved on another device fails with `notFound` and is kept.
  Future<void> deleteSpot(String ownerId, {DateTime? savedAt});
}
