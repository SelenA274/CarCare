import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../shared/data/vehicle_record_store.dart';
import '../../../shared/formatting/calendar_date.dart';
import '../../vehicles/data/vehicle_firestore_mapper.dart';
import '../../vehicles/domain/vehicle.dart';
import '../domain/fuel_record.dart';
import '../domain/fuel_repository.dart';

/// Firestore field names of a refuel.
abstract final class FuelFields {
  static const date = 'date';
  static const time = 'time';
  static const liters = 'liters';
  static const amountAgorot = 'amountAgorot';
  static const odometerKm = 'odometerKm';
  static const fullTank = 'fullTank';
  static const odometerDecreaseConfirmed = 'odometerDecreaseConfirmed';
}

/// Converts refuels to and from Firestore maps. Pure, unit-tested.
///
/// The local date and time are stored as text (`YYYY-MM-DD`, `HH:MM`), like
/// a charge.
abstract final class FuelMapper {
  static Map<String, Object?> toMap(FuelDetails d) => {
    FuelFields.date: CalendarDate.format(d.refueledAt),
    FuelFields.time: CalendarDate.formatTime(d.refueledAt),
    FuelFields.liters: d.liters,
    FuelFields.amountAgorot: d.amountAgorot,
    FuelFields.odometerKm: d.odometerKm,
    FuelFields.fullTank: d.fullTank,
    FuelFields.odometerDecreaseConfirmed: d.odometerDecreaseConfirmed,
  };

  /// `null` when the document is not a valid refuel.
  static FuelRecord? fromMap(String id, Map<String, dynamic> data) {
    final refueledAt = CalendarDate.parseDateTime(
      data[FuelFields.date],
      data[FuelFields.time],
    );
    final liters = data[FuelFields.liters];
    final amount = data[FuelFields.amountAgorot];
    final odometer = data[FuelFields.odometerKm];
    if (refueledAt == null ||
        liters is! num ||
        amount is! num ||
        odometer is! num) {
      return null;
    }
    final vehicleId = data[VehicleRecordStore.vehicleIdField];
    return FuelRecord(
      id: id,
      vehicleId: vehicleId is String ? vehicleId : '',
      details: FuelDetails(
        refueledAt: refueledAt,
        liters: liters.toDouble(),
        amountAgorot: amount.toInt(),
        odometerKm: odometer.toInt(),
        fullTank: data[FuelFields.fullTank] != false,
        odometerDecreaseConfirmed:
            data[FuelFields.odometerDecreaseConfirmed] == true,
      ),
      createdAt: (data[VehicleRecordStore.createdAtField] as Timestamp?)
          ?.toDate(),
    );
  }
}

/// [FuelRepository] backed by Cloud Firestore.
class FirestoreFuelRepository implements FuelRepository {
  FirestoreFuelRepository({FirebaseFirestore? firestore})
    : _store = VehicleRecordStore(firestore: firestore, collection: collection);

  static const String collection = 'fuel';

  final VehicleRecordStore _store;

  static bool _canRefuel(Map<String, dynamic> vehicle) =>
      VehicleType.values
          .asNameMap()[vehicle[VehicleFields.fuelType]]
          ?.canRefuel ??
      false;

  @override
  Stream<List<FuelRecord>> watchRecords(String ownerId, String vehicleId) =>
      _store.watch(ownerId, vehicleId, FuelMapper.fromMap);

  @override
  String newRecordId(String ownerId, String vehicleId) =>
      _store.newId(ownerId, vehicleId);

  @override
  Future<void> saveRecord({
    required String ownerId,
    required String vehicleId,
    required String recordId,
    required bool isNew,
    required FuelDetails details,
  }) => _store.save(
    ownerId: ownerId,
    vehicleId: vehicleId,
    recordId: recordId,
    isNew: isNew,
    fields: FuelMapper.toMap(details),
    canCreateFor: _canRefuel,
  );

  @override
  Future<void> deleteRecord({
    required String ownerId,
    required String vehicleId,
    required String recordId,
  }) =>
      _store.delete(ownerId: ownerId, vehicleId: vehicleId, recordId: recordId);
}
