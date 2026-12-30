// Find My Car: the Firestore mapping, the checks made before a write, the
// server-only stream and the 15 s limit, without Firebase.
// Traceability: FMC PRD §9.1, FMC-FR-02/08/11/12/13, FMC-AC-14,
// FMC-NFR-06. The rules are tested in test_emulator.
import 'dart:async';

import 'package:car_care/features/find_my_car/data/firestore_parking_repository.dart';
import 'package:car_care/features/find_my_car/domain/parking_spot.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/location/geo_point.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide GeoPoint;
import 'package:flutter_test/flutter_test.dart';

final DateTime saved = DateTime(2026, 12, 29, 16, 55);
final DateTime end = DateTime(2026, 12, 29, 18, 0);

Map<String, dynamic> stored({
  Object? savedAt,
  Object? latitude = 32.0853,
  Object? longitude = 34.7818,
  Object? accuracy = 12.5,
  Object? note,
  Object? endTime,
  Object? reminder,
}) => {
  ParkingFields.ownerId: 'alice',
  ParkingFields.savedAt: savedAt ?? Timestamp.fromDate(saved),
  ParkingFields.latitude: latitude,
  ParkingFields.longitude: longitude,
  ParkingFields.accuracyMeters: accuracy,
  ParkingFields.note: note,
  ParkingFields.endTime: endTime,
  ParkingFields.reminderMinutes: reminder,
};

FirebaseException firestoreError(String code) =>
    FirebaseException(plugin: 'cloud_firestore', code: code);

Object mapError(Object error) => toParkingDataException('watch', error);

Matcher failsWith(DataFailure failure) =>
    throwsA(isA<DataException>().having((e) => e.failure, 'failure', failure));

void main() {
  group('ParkingMapper.toNewMap', () {
    test('writes every field, null when not set', () {
      final map = ParkingMapper.toNewMap(
        'alice',
        ParkingSpot(
          savedAt: saved,
          location: const GeoPoint(32.0853, 34.7818),
          accuracyMeters: 12.5,
        ),
      );
      expect(map, {
        ParkingFields.ownerId: 'alice',
        ParkingFields.latitude: 32.0853,
        ParkingFields.longitude: 34.7818,
        ParkingFields.accuracyMeters: 12.5,
        ParkingFields.note: null,
        ParkingFields.endTime: null,
        ParkingFields.reminderMinutes: null,
      });
      // The repository adds the server's time.
      expect(map.containsKey(ParkingFields.savedAt), isFalse);
    });

    test('a note-only spot with an end time and reminder', () {
      final map = ParkingMapper.toNewMap(
        'alice',
        ParkingSpot(
          savedAt: saved,
          note: '  Level -2, B14 ',
          endTime: end,
          reminderMinutes: 15,
        ),
      );
      expect(map[ParkingFields.latitude], isNull);
      expect(map[ParkingFields.longitude], isNull);
      expect(map[ParkingFields.accuracyMeters], isNull);
      expect(map[ParkingFields.note], 'Level -2, B14');
      expect(map[ParkingFields.endTime], Timestamp.fromDate(end));
      expect(map[ParkingFields.reminderMinutes], 15);
    });

    test('never writes an accuracy without a location, or a reminder '
        'without an end time', () {
      final map = ParkingMapper.toNewMap(
        'alice',
        ParkingSpot(
          savedAt: saved,
          accuracyMeters: 10,
          note: 'B14',
          reminderMinutes: 15,
        ),
      );
      expect(map[ParkingFields.accuracyMeters], isNull);
      expect(map[ParkingFields.reminderMinutes], isNull);
    });

    test('an empty note is stored as null', () {
      final map = ParkingMapper.toNewMap(
        'alice',
        ParkingSpot(
          savedAt: saved,
          location: const GeoPoint(1, 2),
          note: '   ',
        ),
      );
      expect(map[ParkingFields.note], isNull);
    });
  });

  test('an edit writes only the note, end time and reminder', () {
    final map = ParkingMapper.toEditMap(
      ParkingSpot(
        savedAt: saved,
        location: const GeoPoint(1, 2),
        accuracyMeters: 5,
        note: 'B14',
        endTime: end,
        reminderMinutes: 30,
      ),
    );
    expect(map.keys, unorderedEquals(ParkingFields.editable));
    expect(map, {
      ParkingFields.note: 'B14',
      ParkingFields.endTime: Timestamp.fromDate(end),
      ParkingFields.reminderMinutes: 30,
    });
    // Clearing writes nulls, so the stored values are removed.
    expect(
      ParkingMapper.toEditMap(ParkingSpot(savedAt: saved)).values,
      everyElement(isNull),
    );
  });

  group('ParkingMapper.fromMap', () {
    test('reads a spot with a location', () {
      final spot = ParkingMapper.fromMap(
        stored(note: 'B14', endTime: Timestamp.fromDate(end), reminder: 10),
      )!;
      expect(spot.savedAt, saved);
      expect(spot.location!.latitude, 32.0853);
      expect(spot.location!.longitude, 34.7818);
      expect(spot.accuracyMeters, 12.5);
      expect(spot.note, 'B14');
      expect(spot.endTime, end);
      expect(spot.reminderMinutes, 10);
    });

    test('reads a note-only spot and integer numbers', () {
      final noteOnly = ParkingMapper.fromMap(
        stored(latitude: null, longitude: null, accuracy: null, note: 'B14'),
      )!;
      expect(noteOnly.hasLocation, isFalse);
      final whole = ParkingMapper.fromMap(
        stored(latitude: 32, longitude: 34, accuracy: 20),
      )!;
      expect(whole.location!.latitude, 32.0);
      expect(whole.accuracyMeters, 20.0);
    });

    test('a spot whose end time and reminder passed is still read '
        '(FMC-AC-14)', () {
      final spot = ParkingMapper.fromMap(
        stored(endTime: Timestamp.fromDate(DateTime(2020)), reminder: 30),
      );
      expect(spot, isNotNull);
      expect(spot!.hasEnded(DateTime(2026)), isTrue);
    });

    test('invalid documents are not read', () {
      final invalid = <String, Map<String, dynamic>>{
        'no time saved': stored()..remove(ParkingFields.savedAt),
        'time saved as text': stored(savedAt: '2026-12-29'),
        'latitude only': stored(longitude: null, accuracy: null),
        'longitude only': stored(latitude: null, accuracy: null),
        'latitude out of range': stored(latitude: 90.5),
        'longitude out of range': stored(longitude: -181),
        'latitude as text': stored(latitude: '32'),
        'accuracy without location': stored(
          latitude: null,
          longitude: null,
          note: 'B14',
        ),
        'accuracy zero': stored(accuracy: 0),
        'note-only without note': stored(
          latitude: null,
          longitude: null,
          accuracy: null,
        ),
        'note too long': stored(note: 'א' * 101),
        'note not text': stored(note: 7),
        'end time as text': stored(endTime: '18:00'),
        'reminder without end time': stored(reminder: 15),
        'reminder not an option': stored(
          endTime: Timestamp.fromDate(end),
          reminder: 20,
        ),
        'reminder as decimal': stored(
          endTime: Timestamp.fromDate(end),
          reminder: 15.0,
        ),
      };
      for (final MapEntry(:key, :value) in invalid.entries) {
        expect(ParkingMapper.fromMap(value), isNull, reason: key);
      }
    });

    test('the mapping round-trips', () {
      final spot = ParkingSpot(
        savedAt: saved,
        location: const GeoPoint(-33.5, 151.25),
        accuracyMeters: 64,
        note: 'קומה 2 🚗',
        endTime: end,
        reminderMinutes: 5,
      );
      final map = {
        ...ParkingMapper.toNewMap('alice', spot),
        ParkingFields.savedAt: Timestamp.fromDate(saved),
      };
      expect(ParkingMapper.fromMap(map), spot);
    });
  });

  group('ParkingWriteCheck', () {
    final current = stored();

    test('an edit needs the same spot', () {
      expect(ParkingWriteCheck.update(current, saved), isNull);
      expect(ParkingWriteCheck.update(null, saved), DataFailure.notFound);
      expect(
        ParkingWriteCheck.update(
          current,
          saved.add(const Duration(microseconds: 1)),
        ),
        DataFailure.notFound,
        reason: 'replaced on another device',
      );
    });

    test('removing', () {
      expect(ParkingWriteCheck.delete(null, null), isNull);
      expect(ParkingWriteCheck.delete(null, saved), isNull, reason: 'gone');
      expect(ParkingWriteCheck.delete(current, null), isNull);
      expect(ParkingWriteCheck.delete(current, saved), isNull);
      expect(
        ParkingWriteCheck.delete(current, DateTime(2026)),
        DataFailure.notFound,
        reason: 'a newer spot is kept',
      );
    });
  });

  group('serverConfirmed (FMC-FR-11)', () {
    const limit = Duration(milliseconds: 60);
    late StreamController<CachedValue<String?>> source;
    late List<Object?> events;
    late StreamSubscription<String?> subscription;

    setUp(() {
      source = StreamController<CachedValue<String?>>();
      events = [];
      subscription = serverConfirmed(
        source.stream,
        timeout: limit,
        mapError: mapError,
      ).listen(events.add, onError: events.add);
    });

    tearDown(() async {
      await subscription.cancel();
      await source.close();
    });

    Future<void> settle([Duration time = Duration.zero]) =>
        Future<void>.delayed(time);

    Matcher network = isA<DataException>().having(
      (e) => e.failure,
      'failure',
      DataFailure.network,
    );

    test('values from the cache are never shown', () async {
      source.add((fromCache: true, value: 'cached'));
      await settle();
      expect(events, isEmpty);
      source.add((fromCache: false, value: 'server'));
      await settle();
      expect(events, ['server']);
    });

    test('no spot is also confirmed by the server', () async {
      source.add((fromCache: false, value: null));
      await settle();
      expect(events, [null]);
    });

    test('offline at the start: one network error after the limit, then '
        'the spot once the connection is back', () async {
      source.add((fromCache: true, value: 'cached'));
      await settle(limit * 3);
      expect(events, [network]);
      source.add((fromCache: true, value: 'cached'));
      await settle(limit * 3);
      expect(events, [network], reason: 'reported once per outage');
      source.add((fromCache: false, value: 'server'));
      await settle();
      expect(events, [network, 'server']);
    });

    test('no answer at all is also a network error', () async {
      await settle(limit * 3);
      expect(events, [network]);
    });

    test('a connection lost later is reported after the limit', () async {
      source.add((fromCache: false, value: 'server'));
      await settle();
      source.add((fromCache: true, value: 'server'));
      await settle(limit ~/ 3);
      expect(events, ['server'], reason: 'not before the limit');
      await settle(limit * 3);
      expect(events, ['server', network]);
    });

    test('a server answer within the limit cancels the error', () async {
      source.add((fromCache: true, value: 'cached'));
      await settle(limit ~/ 3);
      source.add((fromCache: false, value: 'server'));
      await settle(limit * 3);
      expect(events, ['server']);
    });

    test('errors are mapped and the stream keeps listening', () async {
      source.addError(firestoreError('permission-denied'));
      await settle();
      expect(events.single, isA<DataException>());
      expect(
        (events.single! as DataException).failure,
        DataFailure.permissionDenied,
      );
      source.add((fromCache: false, value: 'server'));
      await settle();
      expect(events.last, 'server');
    });

    test('nothing is reported after cancelling', () async {
      await subscription.cancel();
      await settle(limit * 3);
      expect(events, isEmpty);
    });
  });

  group('runParkingOperation (FMC-NFR-06)', () {
    test('success only when the action completed', () async {
      expect(await runParkingOperation('save', () async => 'done'), 'done');
    });

    test('a write the server never confirms fails as network after the '
        'limit, never as success', () async {
      final never = Completer<void>();
      final started = DateTime.now();
      await expectLater(
        runParkingOperation(
          'save',
          () => never.future,
          timeout: const Duration(milliseconds: 60),
        ),
        failsWith(DataFailure.network),
      );
      expect(
        DateTime.now().difference(started),
        greaterThanOrEqualTo(const Duration(milliseconds: 60)),
      );
    });

    test('the default limit is the PRD 15 s', () {
      expect(serverConfirmationTimeout, const Duration(seconds: 15));
    });

    test('offline: the server read fails at once as network', () async {
      for (final code in ['unavailable', 'deadline-exceeded']) {
        await expectLater(
          runParkingOperation('save', () async => throw firestoreError(code)),
          failsWith(DataFailure.network),
          reason: code,
        );
      }
    });

    test('rejected by the rules', () async {
      for (final code in ['permission-denied', 'unauthenticated']) {
        await expectLater(
          runParkingOperation('save', () async => throw firestoreError(code)),
          failsWith(DataFailure.permissionDenied),
          reason: code,
        );
      }
    });

    test('other failures', () async {
      await expectLater(
        runParkingOperation(
          'update',
          () async => throw const DataException(DataFailure.notFound),
        ),
        failsWith(DataFailure.notFound),
      );
      await expectLater(
        runParkingOperation(
          'save',
          () async => throw firestoreError('aborted'),
        ),
        failsWith(DataFailure.unknown),
      );
      await expectLater(
        runParkingOperation('save', () async => throw StateError('x')),
        failsWith(DataFailure.unknown),
      );
      await expectLater(
        runParkingOperation('save', () async => throw TimeoutException('t')),
        failsWith(DataFailure.network),
      );
    });
  });
}
