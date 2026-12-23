import 'dart:async';

import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/features/vehicles/domain/vehicle_repository.dart';
import 'package:car_care/shared/data/data_failure.dart';

/// In-memory [VehicleRepository] for unit and widget tests.
///
/// Follows the contract of the Firestore implementation (idempotent create
/// for the same id, archived vehicles read-only, deletion marks first).
/// Operations can fail with a given [DataFailure] or wait on [gate].
class FakeVehicleRepository implements VehicleRepository {
  FakeVehicleRepository({Iterable<Vehicle> initial = const []}) {
    for (final v in initial) {
      _vehicles[v.id] = v;
    }
  }

  final Map<String, Vehicle> _vehicles = {};
  final StreamController<void> _changes = StreamController.broadcast();
  int _nextId = 1;
  int _clock = 0;

  DataFailure? watchFailure;
  DataFailure? createFailure;
  DataFailure? updateFailure;
  DataFailure? archiveFailure;

  /// Fails the deletion after the vehicle was marked as deleted, like a
  /// network loss part-way.
  DataFailure? deleteFailure;

  /// When set, every write waits for it before finishing.
  Completer<void>? gate;

  int createCalls = 0;
  int updateCalls = 0;
  int odometerCalls = 0;
  int archiveCalls = 0;
  int deleteCalls = 0;
  final List<String?> savedImagePaths = [];

  /// Vehicles of every owner, including those marked as deleted.
  List<Vehicle> get all => _vehicles.values.toList();

  Vehicle? byId(String id) => _vehicles[id];

  @override
  Stream<List<Vehicle>> watchVehicles(String ownerId) async* {
    if (watchFailure != null) throw DataException(watchFailure!);
    yield _of(ownerId);
    await for (final _ in _changes.stream) {
      yield _of(ownerId);
    }
  }

  /// Fails [fetchVehicles], like a server read without a connection.
  DataFailure? fetchFailure;
  int fetchCalls = 0;

  @override
  Future<List<Vehicle>> fetchVehicles(String ownerId) async {
    fetchCalls++;
    if (fetchFailure != null) throw DataException(fetchFailure!);
    return _of(ownerId);
  }

  List<Vehicle> _of(String ownerId) => [
    for (final v in _vehicles.values)
      if (v.ownerId == ownerId) v,
  ]..sort((a, b) => a.createdAt!.compareTo(b.createdAt!));

  @override
  String newVehicleId(String ownerId) => 'vehicle-${_nextId++}';

  @override
  Future<void> saveNewVehicle({
    required String ownerId,
    required String vehicleId,
    required VehicleDetails details,
    String? imagePath,
  }) async {
    createCalls++;
    await gate?.future;
    if (createFailure != null) throw DataException(createFailure!);
    savedImagePaths.add(imagePath);
    final existing = _vehicles[vehicleId];
    if (existing != null && !existing.isActive) {
      throw const DataException(DataFailure.notAllowedInCurrentState);
    }
    _vehicles[vehicleId] = Vehicle(
      id: vehicleId,
      ownerId: ownerId,
      details: details,
      status: VehicleStatus.active,
      imagePath: imagePath,
      createdAt: existing?.createdAt ?? _now(),
    );
    _changed();
    if (createFailureAfterWrite != null) {
      throw DataException(createFailureAfterWrite!);
    }
  }

  /// Fails the creation after it was stored, like a timeout whose write
  /// still reached the server.
  DataFailure? createFailureAfterWrite;

  @override
  Future<void> updateVehicle({
    required String ownerId,
    required String vehicleId,
    required VehicleDetails details,
    String? imagePath,
  }) async {
    updateCalls++;
    await gate?.future;
    if (updateFailure != null) throw DataException(updateFailure!);
    savedImagePaths.add(imagePath);
    final v = _active(vehicleId);
    _vehicles[vehicleId] = _copy(v, details: details, imagePath: imagePath);
    _changed();
  }

  @override
  Future<void> updateOdometer({
    required String ownerId,
    required String vehicleId,
    required int odometerKm,
  }) async {
    odometerCalls++;
    await gate?.future;
    if (updateFailure != null) throw DataException(updateFailure!);
    final v = _active(vehicleId);
    final d = v.details;
    _vehicles[vehicleId] = _copy(
      v,
      details: VehicleDetails(
        make: d.make,
        model: d.model,
        year: d.year,
        vehicleType: d.vehicleType,
        powertrain: d.powertrain,
        batteryCapacityKwh: d.batteryCapacityKwh,
        licensePlate: d.licensePlate,
        odometerKm: odometerKm,
        insuranceExpiry: d.insuranceExpiry,
        licenseExpiry: d.licenseExpiry,
      ),
    );
    _changed();
  }

  @override
  Future<void> archiveVehicle({
    required String ownerId,
    required String vehicleId,
  }) async {
    archiveCalls++;
    await gate?.future;
    if (archiveFailure != null) throw DataException(archiveFailure!);
    final v = _vehicles[vehicleId];
    if (v == null) throw const DataException(DataFailure.notFound);
    if (v.isArchived) return;
    _vehicles[vehicleId] = _copy(v, status: VehicleStatus.archived);
    _changed();
  }

  @override
  Future<void> deleteVehicle({
    required String ownerId,
    required String vehicleId,
  }) async {
    deleteCalls++;
    await gate?.future;
    final v = _vehicles[vehicleId];
    if (v == null) return;
    _vehicles[vehicleId] = _copy(v, status: VehicleStatus.deleted);
    _changed();
    if (deleteFailure != null) throw DataException(deleteFailure!);
    _vehicles.remove(vehicleId);
    _changed();
  }

  Vehicle _active(String id) {
    final v = _vehicles[id];
    if (v == null) throw const DataException(DataFailure.notFound);
    if (!v.isActive) {
      throw const DataException(DataFailure.notAllowedInCurrentState);
    }
    return v;
  }

  static Vehicle _copy(
    Vehicle v, {
    VehicleDetails? details,
    VehicleStatus? status,
    Object? imagePath = _keep,
  }) => Vehicle(
    id: v.id,
    ownerId: v.ownerId,
    details: details ?? v.details,
    status: status ?? v.status,
    imagePath: identical(imagePath, _keep) ? v.imagePath : imagePath as String?,
    createdAt: v.createdAt,
  );

  static const Object _keep = Object();

  DateTime _now() => DateTime(2026, 1, 1).add(Duration(minutes: _clock++));

  void _changed() => _changes.add(null);

  Future<void> dispose() => _changes.close();
}

/// A vehicle for tests.
Vehicle testVehicle({
  String id = 'v1',
  String ownerId = 'u1',
  String make = 'Toyota',
  String model = 'Corolla',
  int year = 2020,
  String? licensePlate = '12-345-67',
  int? odometerKm = 54000,
  VehicleType vehicleType = VehicleType.petrol,
  Powertrain? powertrain,
  double? batteryCapacityKwh,
  DateTime? insuranceExpiry,
  DateTime? licenseExpiry,
  VehicleStatus status = VehicleStatus.active,
  String? imagePath,
  DateTime? createdAt,
}) => Vehicle(
  id: id,
  ownerId: ownerId,
  details: VehicleDetails(
    make: make,
    model: model,
    year: year,
    licensePlate: licensePlate,
    odometerKm: odometerKm,
    vehicleType: vehicleType,
    powertrain: powertrain,
    batteryCapacityKwh: batteryCapacityKwh,
    insuranceExpiry: insuranceExpiry,
    licenseExpiry: licenseExpiry,
  ),
  status: status,
  imagePath: imagePath,
  createdAt: createdAt ?? DateTime(2025, 1, 1),
);
