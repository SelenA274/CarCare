import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../shared/data/vehicle_record_store.dart';
import '../../../shared/formatting/calendar_date.dart';
import '../../vehicles/data/vehicle_firestore_mapper.dart';
import '../../vehicles/domain/vehicle.dart';
import '../domain/charging_record.dart';
import '../domain/charging_repository.dart';

/// Firestore field names of a charge.
abstract final class ChargingFields {
  static const date = 'date';
  static const time = 'time';
  static const energyKwh = 'energyKwh';
  static const location = 'location';
  static const amountAgorot = 'amountAgorot';
  static const tariffPerKwh = 'tariffPerKwh';
  static const odometerKm = 'odometerKm';
  static const batteryBefore = 'batteryBefore';
  static const batteryAfter = 'batteryAfter';
  static const odometerDecreaseConfirmed = 'odometerDecreaseConfirmed';
}

/// Converts charges to and from Firestore maps. Pure, unit-tested.
///
/// The local date and time are stored as text (`YYYY-MM-DD`, `HH:MM`), like
/// every record date: a charge stays on the day and in the month the user
/// chose, whatever time zone the device is in later.
abstract final class ChargingMapper {
  static final RegExp _time = RegExp(r'^([01][0-9]|2[0-3]):([0-5][0-9])$');

  static Map<String, Object?> toMap(ChargingDetails d) => {
    ChargingFields.date: CalendarDate.format(d.chargedAt),
    ChargingFields.time: _formatTime(d.chargedAt),
    ChargingFields.energyKwh: d.energyKwh,
    ChargingFields.location: d.location.name,
    ChargingFields.amountAgorot: d.amountAgorot,
    ChargingFields.tariffPerKwh: d.tariffPerKwh,
    ChargingFields.odometerKm: d.odometerKm,
    ChargingFields.batteryBefore: d.batteryBefore,
    ChargingFields.batteryAfter: d.batteryAfter,
    ChargingFields.odometerDecreaseConfirmed: d.odometerDecreaseConfirmed,
  };

  static String _formatTime(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}';

  /// `null` when the document is not a valid charge.
  static ChargingRecord? fromMap(String id, Map<String, dynamic> data) {
    final date = CalendarDate.parse(data[ChargingFields.date]);
    final time = data[ChargingFields.time];
    final match = time is String ? _time.firstMatch(time) : null;
    final energy = data[ChargingFields.energyKwh];
    final location = ChargingLocation.values
        .asNameMap()[data[ChargingFields.location]];
    final amount = data[ChargingFields.amountAgorot];
    final tariff = data[ChargingFields.tariffPerKwh];
    final odometer = data[ChargingFields.odometerKm];
    final before = data[ChargingFields.batteryBefore];
    final after = data[ChargingFields.batteryAfter];
    if (date == null ||
        match == null ||
        energy is! num ||
        location == null ||
        amount is! num ||
        odometer is! num ||
        before is! num ||
        after is! num) {
      return null;
    }
    final vehicleId = data[VehicleRecordStore.vehicleIdField];
    return ChargingRecord(
      id: id,
      vehicleId: vehicleId is String ? vehicleId : '',
      details: ChargingDetails(
        chargedAt: DateTime(
          date.year,
          date.month,
          date.day,
          int.parse(match.group(1)!),
          int.parse(match.group(2)!),
        ),
        energyKwh: energy.toDouble(),
        location: location,
        amountAgorot: amount.toInt(),
        tariffPerKwh: tariff is num ? tariff.toInt() : null,
        odometerKm: odometer.toInt(),
        batteryBefore: before.toInt(),
        batteryAfter: after.toInt(),
        odometerDecreaseConfirmed:
            data[ChargingFields.odometerDecreaseConfirmed] == true,
      ),
      createdAt: (data[VehicleRecordStore.createdAtField] as Timestamp?)
          ?.toDate(),
    );
  }
}

/// [ChargingRepository] backed by Cloud Firestore.
class FirestoreChargingRepository implements ChargingRepository {
  FirestoreChargingRepository({FirebaseFirestore? firestore})
    : _store = VehicleRecordStore(firestore: firestore, collection: collection);

  static const String collection = 'charging';

  final VehicleRecordStore _store;

  static bool _canCharge(Map<String, dynamic> vehicle) =>
      VehicleType.values
          .asNameMap()[vehicle[VehicleFields.fuelType]]
          ?.canCharge ??
      false;

  @override
  Stream<List<ChargingRecord>> watchRecords(String ownerId, String vehicleId) =>
      _store.watch(ownerId, vehicleId, ChargingMapper.fromMap);

  @override
  String newRecordId(String ownerId, String vehicleId) =>
      _store.newId(ownerId, vehicleId);

  @override
  Future<void> saveRecord({
    required String ownerId,
    required String vehicleId,
    required String recordId,
    required bool isNew,
    required ChargingDetails details,
  }) => _store.save(
    ownerId: ownerId,
    vehicleId: vehicleId,
    recordId: recordId,
    isNew: isNew,
    fields: ChargingMapper.toMap(details),
    canCreateFor: _canCharge,
  );

  @override
  Future<void> deleteRecord({
    required String ownerId,
    required String vehicleId,
    required String recordId,
  }) =>
      _store.delete(ownerId: ownerId, vehicleId: vehicleId, recordId: recordId);
}
