import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../shared/data/data_failure.dart';
import '../../../shared/data/firestore_error_mapper.dart';
import '../../../shared/files/file_store.dart';
import '../../reminders/data/firestore_reminder_repository.dart';
import '../domain/vehicle.dart';
import '../domain/vehicle_repository.dart';
import '../domain/vehicle_storage_paths.dart';
import 'vehicle_child_collections.dart';
import 'vehicle_firestore_mapper.dart';

/// [VehicleRepository] backed by Cloud Firestore.
///
/// Layout: `users/{uid}/vehicles/{vehicleId}`; the owner's uid is also
/// stored in each document (GAR §9.1 "owner ID"). `firestore.rules` allows
/// each user to reach only their own documents (GAR-FR-10).
///
/// Every user-visible write first reads the document from the server and
/// then runs in a transaction, and completes only when the server has
/// confirmed it. Without a connection the server read fails at once, so no
/// write is started that could be queued and applied later, and no "saved"
/// state is shown for data that was not stored (GAR-NFR-05, GAR-NFR-07).
///
/// Saving or editing a vehicle also creates, moves or removes its
/// insurance and licence reminders in the same transaction (F6,
/// REM-FR-01/04), so the vehicle and its reminders never disagree.
///
/// Verified on the Android emulator: with a real connection loss
/// (airplane mode) a transaction fails with `unavailable` and is not
/// applied later; with the SDK's own `disableNetwork()` a transaction is
/// queued and applied on reconnect, which the server read prevents.
class FirestoreVehicleRepository implements VehicleRepository {
  FirestoreVehicleRepository({
    FirebaseFirestore? firestore,
    required this._fileStore,
    this._childCollections = vehicleChildCollections,
  }) : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// `null` when file storage is not configured in this build.
  final FileStore? _fileStore;
  final List<String> _childCollections;

  /// Documents deleted per batch (Firestore allows up to 500 writes).
  static const int _deleteBatchSize = 400;

  CollectionReference<Map<String, dynamic>> _vehicles(String ownerId) =>
      _db.collection('users').doc(ownerId).collection('vehicles');

  @override
  Stream<List<Vehicle>> watchVehicles(String ownerId) =>
      _vehicles(ownerId)
          .orderBy(VehicleFields.createdAt)
          .snapshots()
          .map(
            (snapshot) => [
              for (final doc in snapshot.docs)
                VehicleFirestoreMapper.fromDocument(doc.id, doc.data()),
            ],
          )
          .transform(
            StreamTransformer.fromHandlers(
              handleError: (error, stackTrace, sink) =>
                  sink.addError(_toDataException('watch', error), stackTrace),
            ),
          );

  @override
  Future<List<Vehicle>> fetchVehicles(String ownerId) =>
      _run('fetch', () async {
        // No orderBy: every document is returned, whatever its fields.
        final snapshot = await _vehicles(
          ownerId,
        ).get(const GetOptions(source: Source.server));
        return [
          for (final doc in snapshot.docs)
            VehicleFirestoreMapper.fromDocument(doc.id, doc.data()),
        ];
      });

  @override
  String newVehicleId(String ownerId) => _vehicles(ownerId).doc().id;

  @override
  Future<void> saveNewVehicle({
    required String ownerId,
    required String vehicleId,
    required VehicleDetails details,
    String? imagePath,
  }) => _run('create', () async {
    final ref = _vehicles(ownerId).doc(vehicleId);
    await _requireServer(ref);
    final fields = VehicleFirestoreMapper.detailsToMap(
      details,
      imagePath: imagePath,
    );
    final outcome = await _db.runTransaction((tx) async {
      final snapshot = await tx.get(ref);
      final reminders = await VehicleDateReminderWrites.read(tx, ref);
      void writeReminders() => VehicleDateReminderWrites.write(
        tx,
        vehicleRef: ref,
        ownerId: ownerId,
        vehicleId: vehicleId,
        vehicleData: fields,
        existing: reminders,
      );
      if (!snapshot.exists) {
        tx.set(ref, {
          ...fields,
          VehicleFields.ownerId: ownerId,
          VehicleFields.status: VehicleStatus.active.name,
          VehicleFields.createdAt: FieldValue.serverTimestamp(),
          VehicleFields.updatedAt: FieldValue.serverTimestamp(),
        });
        writeReminders();
        return _Outcome.done;
      }
      // A retry after an earlier attempt reached the server: save the
      // current form values into the same vehicle, never a second one.
      if (_statusOf(snapshot) != VehicleStatus.active) {
        return _Outcome.notAllowed;
      }
      tx.update(ref, {
        ...fields,
        VehicleFields.updatedAt: FieldValue.serverTimestamp(),
      });
      writeReminders();
      return _Outcome.done;
    }, timeout: serverConfirmationTimeout);
    _check(outcome);
  });

  @override
  Future<void> updateVehicle({
    required String ownerId,
    required String vehicleId,
    required VehicleDetails details,
    String? imagePath,
  }) => _updateActive(
    'update',
    ownerId,
    vehicleId,
    VehicleFirestoreMapper.detailsToMap(details, imagePath: imagePath),
    withDateReminders: true,
  );

  @override
  Future<void> updateOdometer({
    required String ownerId,
    required String vehicleId,
    required int odometerKm,
  }) {
    if (odometerKm < 0) {
      throw ArgumentError.value(odometerKm, 'odometerKm', 'Must be >= 0');
    }
    return _updateActive('odometer', ownerId, vehicleId, {
      VehicleFields.odometerKm: odometerKm,
    });
  }

  Future<void> _updateActive(
    String operation,
    String ownerId,
    String vehicleId,
    Map<String, Object?> fields, {
    bool withDateReminders = false,
  }) => _run(operation, () async {
    final ref = _vehicles(ownerId).doc(vehicleId);
    await _requireServer(ref);
    final outcome = await _db.runTransaction((tx) async {
      final snapshot = await tx.get(ref);
      if (!snapshot.exists) return _Outcome.notFound;
      if (_statusOf(snapshot) != VehicleStatus.active) {
        return _Outcome.notAllowed;
      }
      final reminders = withDateReminders
          ? await VehicleDateReminderWrites.read(tx, ref)
          : null;
      tx.update(ref, {
        ...fields,
        VehicleFields.updatedAt: FieldValue.serverTimestamp(),
      });
      if (reminders != null) {
        VehicleDateReminderWrites.write(
          tx,
          vehicleRef: ref,
          ownerId: ownerId,
          vehicleId: vehicleId,
          vehicleData: fields,
          existing: reminders,
        );
      }
      return _Outcome.done;
    }, timeout: serverConfirmationTimeout);
    _check(outcome);
  });

  @override
  Future<void> archiveVehicle({
    required String ownerId,
    required String vehicleId,
  }) => _run('archive', () async {
    final ref = _vehicles(ownerId).doc(vehicleId);
    await _requireServer(ref);
    final outcome = await _db.runTransaction((tx) async {
      final snapshot = await tx.get(ref);
      if (!snapshot.exists) return _Outcome.notFound;
      switch (_statusOf(snapshot)) {
        case VehicleStatus.archived:
          return _Outcome.done;
        case VehicleStatus.deleted:
          return _Outcome.notAllowed;
        case VehicleStatus.active:
          tx.update(ref, {
            VehicleFields.status: VehicleStatus.archived.name,
            VehicleFields.updatedAt: FieldValue.serverTimestamp(),
          });
          return _Outcome.done;
      }
    }, timeout: serverConfirmationTimeout);
    _check(outcome);
  });

  @override
  Future<void> deleteVehicle({
    required String ownerId,
    required String vehicleId,
  }) => _run('delete', timeout: _deletionTimeout, () async {
    final ref = _vehicles(ownerId).doc(vehicleId);
    await _requireServer(ref);

    // 1. Mark as deleted: the vehicle disappears from every list, and the
    //    rules only allow removing a vehicle in this state.
    final marked = await _db.runTransaction<_DeletionMark>((tx) async {
      final snapshot = await tx.get(ref);
      if (!snapshot.exists) return const _DeletionMark(exists: false);
      if (_statusOf(snapshot) != VehicleStatus.deleted) {
        tx.update(ref, {
          VehicleFields.status: VehicleStatus.deleted.name,
          VehicleFields.updatedAt: FieldValue.serverTimestamp(),
        });
      }
      return _DeletionMark(
        exists: true,
        imagePath: snapshot.data()?[VehicleFields.imagePath] as String?,
      );
    }, timeout: serverConfirmationTimeout);
    if (!marked.exists) return; // Already deleted (e.g. on another device).

    // 2. Files: everything under the vehicle's storage folder.
    final fileStore = _fileStore;
    if (fileStore != null) {
      await fileStore.deleteFolder(
        VehicleStoragePaths.vehicleFolder(ownerId, vehicleId),
      );
    } else if (marked.imagePath != null) {
      // The image cannot be removed in this build; stop before the record
      // that points to it is removed, so the deletion can be completed.
      throw const DataException(DataFailure.fileStorageUnavailable);
    }

    // 3. Sub-data registered by the features (empty in F1).
    for (final collection in _childCollections) {
      await _deleteCollection(ref.collection(collection));
    }

    // 4. The vehicle itself, last.
    await _requireServer(ref);
    await _db.runTransaction<void>((tx) async {
      final snapshot = await tx.get(ref);
      if (snapshot.exists) tx.delete(ref);
    }, timeout: serverConfirmationTimeout);
  });

  Future<void> _deleteCollection(
    CollectionReference<Map<String, dynamic>> collection,
  ) async {
    while (true) {
      final page = await collection
          .limit(_deleteBatchSize)
          .get(const GetOptions(source: Source.server))
          .timeout(serverConfirmationTimeout);
      if (page.docs.isEmpty) return;
      final batch = _db.batch();
      for (final doc in page.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit().timeout(serverConfirmationTimeout);
    }
  }

  /// Fails with `unavailable` (reported as [DataFailure.network]) when the
  /// server cannot be reached, before any write is started.
  static Future<void> _requireServer(
    DocumentReference<Map<String, dynamic>> ref,
  ) => ref.get(const GetOptions(source: Source.server));

  static VehicleStatus _statusOf(DocumentSnapshot<Map<String, dynamic>> s) =>
      VehicleFirestoreMapper.statusFromName(
        s.data()?[VehicleFields.status] as String?,
      );

  static void _check(_Outcome outcome) => switch (outcome) {
    _Outcome.done => null,
    _Outcome.notFound => throw const DataException(DataFailure.notFound),
    _Outcome.notAllowed => throw const DataException(
      DataFailure.notAllowedInCurrentState,
    ),
  };

  /// Runs [action] and reports every failure as a [DataException].
  ///
  /// [timeout] bounds the whole operation, including transaction retries:
  /// a write the server has not confirmed by then is shown as failed and
  /// can be retried (GAR-NFR-07, 15 s PROPOSED).
  Future<T> _run<T>(
    String operation,
    Future<T> Function() action, {
    Duration timeout = serverConfirmationTimeout,
  }) async {
    try {
      return await action().timeout(timeout);
    } catch (error) {
      throw _toDataException(operation, error);
    }
  }

  /// Deletion makes several server round trips (each bounded by
  /// [serverConfirmationTimeout]), so the whole operation gets longer.
  static const Duration _deletionTimeout = Duration(seconds: 60);

  static DataException _toDataException(String operation, Object error) {
    final DataException result = switch (error) {
      DataException() => error,
      FirebaseException(:final code) => DataException(
        mapFirestoreErrorCode(code),
      ),
      TimeoutException() => const DataException(DataFailure.network),
      _ => const DataException(DataFailure.unknown),
    };
    if (kDebugMode && error is! DataException) {
      // Never logs vehicle details or ids (GAR-NFR-03).
      final code = error is FirebaseException ? error.code : error.runtimeType;
      debugPrint('[CarCare][vehicles] $operation failed: $code');
    }
    return result;
  }
}

enum _Outcome { done, notFound, notAllowed }

class _DeletionMark {
  const _DeletionMark({required this.exists, this.imagePath});

  final bool exists;
  final String? imagePath;
}
