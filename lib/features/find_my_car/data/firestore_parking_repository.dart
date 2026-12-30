import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' hide GeoPoint;
import 'package:flutter/foundation.dart';

import '../../../shared/data/data_failure.dart';
import '../../../shared/data/firestore_error_mapper.dart';
import '../../../shared/location/geo_point.dart';
import '../domain/parking_repository.dart';
import '../domain/parking_spot.dart';
import '../domain/parking_validators.dart';

/// Firestore field names of the parking spot (FMC PRD §9.1). Every field
/// is always written, null when not set, as `firestore.rules` expects.
abstract final class ParkingFields {
  static const ownerId = 'ownerId';
  static const savedAt = 'savedAt';
  static const latitude = 'latitude';
  static const longitude = 'longitude';
  static const accuracyMeters = 'accuracyMeters';
  static const note = 'note';
  static const endTime = 'endTime';
  static const reminderMinutes = 'reminderMinutes';

  /// The fields an edit may change (FMC-FR-05, FR-07).
  static const editable = [note, endTime, reminderMinutes];
}

/// Converts the parking spot to and from Firestore maps. Pure, unit-tested.
///
/// The end time is an instant (a `Timestamp`), so the rules can compare it
/// with the server's time.
abstract final class ParkingMapper {
  /// A new or replacing spot, without [ParkingFields.savedAt] (the
  /// repository adds the server's time).
  static Map<String, Object?> toNewMap(String ownerId, ParkingSpot spot) => {
    ParkingFields.ownerId: ownerId,
    ParkingFields.latitude: spot.location?.latitude,
    ParkingFields.longitude: spot.location?.longitude,
    ParkingFields.accuracyMeters: spot.hasLocation ? spot.accuracyMeters : null,
    ...toEditMap(spot),
  };

  /// The editable details only.
  static Map<String, Object?> toEditMap(ParkingSpot spot) => {
    ParkingFields.note: ParkingValidators.normalizeNote(spot.note),
    ParkingFields.endTime: spot.endTime == null
        ? null
        : Timestamp.fromDate(spot.endTime!),
    ParkingFields.reminderMinutes: spot.endTime == null
        ? null
        : spot.reminderMinutes,
  };

  /// `null` when the document is not a valid spot. A spot whose end time
  /// or reminder has passed is valid (FMC-AC-14).
  static ParkingSpot? fromMap(Map<String, dynamic> data) {
    final savedAt = data[ParkingFields.savedAt];
    final latitude = data[ParkingFields.latitude];
    final longitude = data[ParkingFields.longitude];
    final accuracy = data[ParkingFields.accuracyMeters];
    final note = data[ParkingFields.note];
    final endTime = data[ParkingFields.endTime];
    final reminder = data[ParkingFields.reminderMinutes];
    if (savedAt is! Timestamp ||
        (latitude != null && latitude is! num) ||
        (longitude != null && longitude is! num) ||
        (accuracy != null && accuracy is! num) ||
        (note != null && note is! String) ||
        (endTime != null && endTime is! Timestamp) ||
        (reminder != null && reminder is! int) ||
        ParkingValidators.coordinates(
              (latitude as num?)?.toDouble(),
              (longitude as num?)?.toDouble(),
            ) !=
            null) {
      return null;
    }
    final spot = ParkingSpot(
      savedAt: savedAt.toDate(),
      location: latitude == null
          ? null
          : GeoPoint(latitude.toDouble(), (longitude as num).toDouble()),
      accuracyMeters: (accuracy as num?)?.toDouble(),
      note: note as String?,
      endTime: (endTime as Timestamp?)?.toDate(),
      reminderMinutes: reminder as int?,
    );
    return ParkingValidators.stored(spot).isEmpty ? spot : null;
  }

  /// The time [data] was saved, or null.
  static DateTime? savedAtOf(Map<String, dynamic>? data) {
    final value = data?[ParkingFields.savedAt];
    return value is Timestamp ? value.toDate() : null;
  }
}

/// The checks made in the transaction before an edit or a removal. Pure,
/// unit-tested.
abstract final class ParkingWriteCheck {
  /// An edit needs the same spot: it still exists and was saved at
  /// [savedAt].
  static DataFailure? update(Map<String, dynamic>? current, DateTime savedAt) =>
      ParkingMapper.savedAtOf(current) == savedAt ? null : DataFailure.notFound;

  /// Removing a spot that is already gone succeeds; with [savedAt], a
  /// different spot is kept.
  static DataFailure? delete(Map<String, dynamic>? current, DateTime? savedAt) {
    if (current == null || savedAt == null) return null;
    return ParkingMapper.savedAtOf(current) == savedAt
        ? null
        : DataFailure.notFound;
  }
}

/// A snapshot and whether it came from the device's cache.
typedef CachedValue<T> = ({bool fromCache, T value});

/// Emits only values confirmed by the server (FMC-FR-11). Values from the
/// cache are dropped; when no server value arrives within [timeout] (at the
/// start, or after a cached one), a [DataException] (network) is reported
/// once, and the stream keeps listening. Source errors are mapped with
/// [mapError]. Pure, unit-tested.
Stream<T> serverConfirmed<T>(
  Stream<CachedValue<T>> source, {
  Duration timeout = serverConfirmationTimeout,
  required Object Function(Object error) mapError,
}) {
  late final StreamController<T> controller;
  StreamSubscription<CachedValue<T>>? subscription;
  Timer? waiting;

  void wait() => waiting ??= Timer(
    timeout,
    () => controller.addError(const DataException(DataFailure.network)),
  );

  void confirmed() {
    waiting?.cancel();
    waiting = null;
  }

  controller = StreamController<T>(
    onListen: () {
      wait();
      subscription = source.listen(
        (snapshot) {
          if (snapshot.fromCache) {
            wait();
          } else {
            confirmed();
            controller.add(snapshot.value);
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          confirmed();
          controller.addError(mapError(error), stackTrace);
        },
        onDone: () {
          confirmed();
          controller.close();
        },
      );
    },
    onPause: () => subscription?.pause(),
    onResume: () => subscription?.resume(),
    onCancel: () {
      confirmed();
      return subscription?.cancel();
    },
  );
  return controller.stream;
}

/// Runs a write with the PRD's limit and maps every failure to a
/// [DataException]. A timeout is reported as [DataFailure.network], never
/// as success. Pure, unit-tested.
@visibleForTesting
Future<T> runParkingOperation<T>(
  String operation,
  Future<T> Function() action, {
  Duration timeout = serverConfirmationTimeout,
}) async {
  try {
    return await action().timeout(timeout);
  } catch (error) {
    throw toParkingDataException(operation, error);
  }
}

@visibleForTesting
DataException toParkingDataException(String operation, Object error) {
  final DataException result = switch (error) {
    DataException() => error,
    FirebaseException(:final code) => DataException(
      mapFirestoreErrorCode(code),
    ),
    TimeoutException() => const DataException(DataFailure.network),
    _ => const DataException(DataFailure.unknown),
  };
  if (kDebugMode && error is! DataException) {
    // Never logs the location, the note or the account (FMC-NFR-05).
    final code = error is FirebaseException ? error.code : error.runtimeType;
    debugPrint('[CarCare][parking] $operation failed: $code');
  }
  return result;
}

/// [ParkingRepository] backed by Cloud Firestore.
///
/// Follows the saving rules of the other repositories
/// (`VehicleRecordStore`): every write first reads the spot from the server
/// (without a connection this fails at once, so nothing is queued), then
/// runs in a transaction, which the SDK never queues offline. The whole
/// operation must finish within [serverConfirmationTimeout] (15 s,
/// FMC-NFR-06).
///
/// Limitation: a commit that reached the server just as the limit ran out
/// may still be applied after the failure was reported. It can only be
/// the change the user asked for, to the single document; it never creates
/// a second spot, an edit or removal never touches a newer spot (checked by
/// the time saved), and [watchSpot] shows the server's state.
class FirestoreParkingRepository implements ParkingRepository {
  FirestoreParkingRepository({this._firestore});

  static const String collection = 'parking';
  static const String documentId = 'current';

  final FirebaseFirestore? _firestore;

  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _spot(String ownerId) => _db
      .collection('users')
      .doc(ownerId)
      .collection(collection)
      .doc(documentId);

  @override
  Stream<ParkingSpot?> watchSpot(String ownerId) => serverConfirmed(
    _spot(ownerId)
        .snapshots(includeMetadataChanges: true)
        .map(
          (doc) => (
            fromCache: doc.metadata.isFromCache,
            value: doc.exists ? ParkingMapper.fromMap(doc.data()!) : null,
          ),
        ),
    mapError: (error) => toParkingDataException('watch', error),
  );

  @override
  Future<void> saveNewSpot(String ownerId, ParkingSpot spot) =>
      runParkingOperation('save', () async {
        final ref = _spot(ownerId);
        await _requireServer(ref);
        await _db.runTransaction<void>(
          (tx) async => tx.set(ref, {
            ...ParkingMapper.toNewMap(ownerId, spot),
            ParkingFields.savedAt: FieldValue.serverTimestamp(),
          }),
          timeout: serverConfirmationTimeout,
          maxAttempts: 1,
        );
      });

  @override
  Future<void> updateSpot(String ownerId, ParkingSpot spot) =>
      runParkingOperation('update', () async {
        final ref = _spot(ownerId);
        await _requireServer(ref);
        final failure = await _db.runTransaction<DataFailure?>(
          (tx) async {
            final current = await tx.get(ref);
            final failure = ParkingWriteCheck.update(
              current.data(),
              spot.savedAt,
            );
            if (failure == null) tx.update(ref, ParkingMapper.toEditMap(spot));
            return failure;
          },
          timeout: serverConfirmationTimeout,
          maxAttempts: 1,
        );
        if (failure != null) throw DataException(failure);
      });

  @override
  Future<void> deleteSpot(String ownerId, {DateTime? savedAt}) =>
      runParkingOperation('delete', () async {
        final ref = _spot(ownerId);
        await _requireServer(ref);
        final failure = await _db.runTransaction<DataFailure?>(
          (tx) async {
            final current = await tx.get(ref);
            final failure = ParkingWriteCheck.delete(current.data(), savedAt);
            if (failure == null && current.exists) tx.delete(ref);
            return failure;
          },
          timeout: serverConfirmationTimeout,
          maxAttempts: 1,
        );
        if (failure != null) throw DataException(failure);
      });

  /// Fails with `unavailable` (reported as [DataFailure.network]) when the
  /// server cannot be reached, before any write is started.
  static Future<void> _requireServer(
    DocumentReference<Map<String, dynamic>> ref,
  ) => ref.get(const GetOptions(source: Source.server));
}
