import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'data_failure.dart';
import 'firestore_error_mapper.dart';

/// Firestore access for records stored under one vehicle:
/// `users/{uid}/vehicles/{vehicleId}/{collection}/{recordId}`
/// (maintenance, fuel, charging, expenses, reminders).
///
/// Shared by the record features so they follow the same saving rules as
/// GAR (docs/architecture/architecture.md §6):
///
/// * Every write first reads the vehicle from the server, then runs in a
///   transaction that checks the vehicle still exists and is active
///   (archived vehicles are read-only). Without a connection the server
///   read fails at once, so nothing is queued and shown as saved later.
/// * A write completes only when the server confirmed it, within
///   [serverConfirmationTimeout]; otherwise it fails with
///   [DataFailure.network] and can be retried.
/// * A new record's id is chosen once per form, and saving the same id
///   again updates that record, so a double tap or a retry never creates a
///   second record (NFR-09).
/// * Ownership: the path contains the signed-in uid, every record also
///   stores `ownerId` and `vehicleId`, and `firestore.rules` checks both.
class VehicleRecordStore {
  VehicleRecordStore({this._firestore, required this.collection});

  final FirebaseFirestore? _firestore;

  /// The sub-collection name, e.g. `maintenance`.
  final String collection;

  /// Resolved on first use, so the store can be created before Firebase
  /// is initialized.
  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  static const String ownerIdField = 'ownerId';
  static const String vehicleIdField = 'vehicleId';
  static const String createdAtField = 'createdAt';
  static const String updatedAtField = 'updatedAt';

  DocumentReference<Map<String, dynamic>> _vehicle(
    String ownerId,
    String vehicleId,
  ) => _db
      .collection('users')
      .doc(ownerId)
      .collection('vehicles')
      .doc(vehicleId);

  CollectionReference<Map<String, dynamic>> _records(
    String ownerId,
    String vehicleId,
  ) => _vehicle(ownerId, vehicleId).collection(collection);

  /// All records of the vehicle, updated live. Records are mapped with
  /// [fromMap]; a document that cannot be mapped is skipped, so one bad
  /// record never hides the others.
  Stream<List<T>> watch<T>(
    String ownerId,
    String vehicleId,
    T? Function(String id, Map<String, dynamic> data) fromMap,
  ) => _records(ownerId, vehicleId)
      .snapshots()
      .map(
        (snapshot) => [for (final doc in snapshot.docs) ?_tryMap(fromMap, doc)],
      )
      .transform(
        StreamTransformer.fromHandlers(
          handleError: (error, stackTrace, sink) =>
              sink.addError(_toDataException('watch', error), stackTrace),
        ),
      );

  static T? _tryMap<T>(
    T? Function(String id, Map<String, dynamic> data) fromMap,
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    try {
      return fromMap(doc.id, doc.data());
    } catch (_) {
      return null;
    }
  }

  /// The record [recordId], or `null` when it does not exist. Read from the
  /// server when it can be reached, otherwise from the local cache; fails
  /// with a [DataException] (for example [DataFailure.permissionDenied]).
  Future<Map<String, dynamic>?> fetch({
    required String ownerId,
    required String vehicleId,
    required String recordId,
  }) => _run('read', () async {
    final doc = await _records(ownerId, vehicleId).doc(recordId).get();
    return doc.data();
  });

  /// A new, unique record id (kept by the form for every retry).
  String newId(String ownerId, String vehicleId) =>
      _records(ownerId, vehicleId).doc().id;

  /// Creates or updates the record [recordId] with [fields].
  ///
  /// With [isNew] the record is created, or updated if an earlier attempt
  /// already reached the server. Without it, the record must still exist
  /// (an edit never brings back a record deleted on another device).
  ///
  /// Fails with [DataFailure.notFound] when the vehicle (or, for an edit,
  /// the record) no longer exists, and with
  /// [DataFailure.notAllowedInCurrentState] when the vehicle is not active.
  ///
  /// [canCreateFor] decides from the vehicle's data whether a new record
  /// fits it; if not, the save fails with
  /// [DataFailure.notAllowedForVehicleType]. Existing records can still be
  /// changed (GAR-AC-15).
  ///
  /// [alsoDelete] are other documents of the same vehicle removed in the
  /// same transaction (e.g. a reminder that no longer applies).
  Future<void> save({
    required String ownerId,
    required String vehicleId,
    required String recordId,
    required bool isNew,
    required Map<String, Object?> fields,
    bool Function(Map<String, dynamic> vehicle)? canCreateFor,
    List<VehicleDocument> alsoDelete = const [],
  }) => _run('save', () async {
    final vehicleRef = _vehicle(ownerId, vehicleId);
    final ref = _records(ownerId, vehicleId).doc(recordId);
    await _requireServer(vehicleRef);
    final outcome = await _db.runTransaction((tx) async {
      final vehicle = await tx.get(vehicleRef);
      if (!vehicle.exists) return _Outcome.notFound;
      if (vehicle.data()?['status'] != 'active') return _Outcome.notAllowed;
      final existing = await tx.get(ref);
      if (!existing.exists) {
        if (!isNew) return _Outcome.notFound;
        if (canCreateFor != null && !canCreateFor(vehicle.data() ?? const {})) {
          return _Outcome.wrongType;
        }
        tx.set(ref, {
          ...fields,
          ownerIdField: ownerId,
          vehicleIdField: vehicleId,
          createdAtField: FieldValue.serverTimestamp(),
          updatedAtField: FieldValue.serverTimestamp(),
        });
      } else {
        tx.update(ref, {
          ...fields,
          updatedAtField: FieldValue.serverTimestamp(),
        });
      }
      _deleteAll(tx, ownerId, vehicleId, alsoDelete);
      return _Outcome.done;
    }, timeout: serverConfirmationTimeout);
    _check(outcome);
  });

  /// Deletes the record and returns its last data, so the caller can remove
  /// files it referenced. Deleting a record that is already gone succeeds
  /// and returns `null`.
  ///
  /// Records of an archived vehicle are kept (read-only, GAR-FR-08):
  /// fails with [DataFailure.notAllowedInCurrentState].
  ///
  /// [alsoDelete] are removed in the same transaction, also when the record
  /// itself is already gone.
  Future<Map<String, dynamic>?> delete({
    required String ownerId,
    required String vehicleId,
    required String recordId,
    List<VehicleDocument> alsoDelete = const [],
  }) => _run('delete', () async {
    final vehicleRef = _vehicle(ownerId, vehicleId);
    final ref = _records(ownerId, vehicleId).doc(recordId);
    await _requireServer(vehicleRef);
    final result = await _db.runTransaction<_Deleted>((tx) async {
      final vehicle = await tx.get(vehicleRef);
      if (vehicle.exists && vehicle.data()?['status'] != 'active') {
        return const _Deleted(_Outcome.notAllowed, null);
      }
      final existing = await tx.get(ref);
      _deleteAll(tx, ownerId, vehicleId, alsoDelete);
      if (!existing.exists) return const _Deleted(_Outcome.done, null);
      tx.delete(ref);
      return _Deleted(_Outcome.done, existing.data());
    }, timeout: serverConfirmationTimeout);
    _check(result.outcome);
    return result.data;
  });

  /// Runs [action] in one transaction that first checks the vehicle exists
  /// and is active, with the same server check, time limit and error
  /// mapping as [save]. For writes that span several documents of the
  /// vehicle (e.g. an invoice and the record created from it).
  ///
  /// [action] gets the transaction, the vehicle's sub-collections by name
  /// and the vehicle's data as read in the transaction, and returns `null`
  /// on success or the [DataFailure] to report (the transaction then
  /// writes nothing).
  Future<void> runVehicleTransaction({
    required String ownerId,
    required String vehicleId,
    required String operation,
    required Future<DataFailure?> Function(
      Transaction tx,
      CollectionReference<Map<String, dynamic>> Function(String collection)
      collectionOf,
      Map<String, dynamic> vehicle,
    )
    action,
  }) => _run(operation, () async {
    final vehicleRef = _vehicle(ownerId, vehicleId);
    await _requireServer(vehicleRef);
    final failure = await _db.runTransaction<DataFailure?>((tx) async {
      final vehicle = await tx.get(vehicleRef);
      if (!vehicle.exists) return DataFailure.notFound;
      final data = vehicle.data() ?? const <String, dynamic>{};
      if (data['status'] != 'active') {
        return DataFailure.notAllowedInCurrentState;
      }
      return action(tx, vehicleRef.collection, data);
    }, timeout: serverConfirmationTimeout);
    if (failure != null) throw DataException(failure);
  });

  void _deleteAll(
    Transaction tx,
    String ownerId,
    String vehicleId,
    List<VehicleDocument> documents,
  ) {
    for (final d in documents) {
      tx.delete(
        _vehicle(ownerId, vehicleId).collection(d.collection).doc(d.id),
      );
    }
  }

  /// Fails with `unavailable` (reported as [DataFailure.network]) when the
  /// server cannot be reached, before any write is started.
  static Future<void> _requireServer(
    DocumentReference<Map<String, dynamic>> ref,
  ) => ref.get(const GetOptions(source: Source.server));

  static void _check(_Outcome outcome) => switch (outcome) {
    _Outcome.done => null,
    _Outcome.notFound => throw const DataException(DataFailure.notFound),
    _Outcome.notAllowed => throw const DataException(
      DataFailure.notAllowedInCurrentState,
    ),
    _Outcome.wrongType => throw const DataException(
      DataFailure.notAllowedForVehicleType,
    ),
  };

  Future<T> _run<T>(String operation, Future<T> Function() action) async {
    try {
      return await action().timeout(serverConfirmationTimeout);
    } catch (error) {
      throw _toDataException(operation, error);
    }
  }

  DataException _toDataException(String operation, Object error) {
    final DataException result = switch (error) {
      DataException() => error,
      FirebaseException(:final code) => DataException(
        mapFirestoreErrorCode(code),
      ),
      TimeoutException() => const DataException(DataFailure.network),
      _ => const DataException(DataFailure.unknown),
    };
    if (kDebugMode && error is! DataException) {
      // Never logs record contents or ids (NFR-05).
      final code = error is FirebaseException ? error.code : error.runtimeType;
      debugPrint('[CarCare][$collection] $operation failed: $code');
    }
    return result;
  }
}

enum _Outcome { done, notFound, notAllowed, wrongType }

class _Deleted {
  const _Deleted(this.outcome, this.data);
  final _Outcome outcome;
  final Map<String, dynamic>? data;
}

/// A document in one of a vehicle's sub-collections.
typedef VehicleDocument = ({String collection, String id});
