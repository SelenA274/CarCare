import 'charging_record.dart';

/// Stores charges
/// (`users/{uid}/vehicles/{vehicleId}/charging/{recordId}`).
///
/// Every write completes only after the server confirmed it and fails with
/// a `DataException` otherwise (FUEL-FR-10). A new charge needs an active
/// electric or plug-in hybrid vehicle (FUEL-FR-11); existing charges can
/// still be changed after the vehicle's type was changed (GAR-AC-15).
abstract interface class ChargingRepository {
  /// The vehicle's charges, live, in no particular order.
  Stream<List<ChargingRecord>> watchRecords(String ownerId, String vehicleId);

  /// A new record id, kept by the form for every retry (NFR-09).
  String newRecordId(String ownerId, String vehicleId);

  /// Creates ([isNew]) or updates the charge; an edit updates the same
  /// record.
  Future<void> saveRecord({
    required String ownerId,
    required String vehicleId,
    required String recordId,
    required bool isNew,
    required ChargingDetails details,
  });

  Future<void> deleteRecord({
    required String ownerId,
    required String vehicleId,
    required String recordId,
  });
}
