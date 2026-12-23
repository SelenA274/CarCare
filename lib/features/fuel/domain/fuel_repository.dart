import 'fuel_record.dart';

/// Stores refuellings (`users/{uid}/vehicles/{vehicleId}/fuel/{recordId}`).
///
/// Every write completes only after the server confirmed it and fails with
/// a `DataException` otherwise (FUEL-FR-10). Refuels can be added or
/// changed only while the vehicle is active, and a new refuel needs a
/// vehicle type that is refuelled (FUEL-FR-11).
abstract interface class FuelRepository {
  /// The vehicle's refuels, live, in no particular order.
  Stream<List<FuelRecord>> watchRecords(String ownerId, String vehicleId);

  /// A new record id, kept by the form for every retry (NFR-09).
  String newRecordId(String ownerId, String vehicleId);

  /// Creates ([isNew]) or updates the refuel; an edit updates the same
  /// record.
  Future<void> saveRecord({
    required String ownerId,
    required String vehicleId,
    required String recordId,
    required bool isNew,
    required FuelDetails details,
  });

  Future<void> deleteRecord({
    required String ownerId,
    required String vehicleId,
    required String recordId,
  });
}
