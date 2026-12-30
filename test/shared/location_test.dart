// Shared device location (main PRD §12): the approximate reading of Garage
// Finder (GRF) stays as it was, and the precise reading of Find My Car
// (FMC-FR-02 – FMC-FR-04) returns the accuracy and stops after 15 seconds.
import 'dart:async';

import 'package:car_care/shared/location/device_location.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

Position _position({double accuracy = 8}) => Position(
  latitude: 32.7922,
  longitude: 35.5312,
  timestamp: DateTime(2026, 12, 29, 10),
  accuracy: accuracy,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

/// A [PositionReader] that records the settings it was given.
class _Reader {
  _Reader(this.answer);

  /// The position, or an error to throw; `null`: never answers.
  Object? answer;
  final List<LocationSettings> settings = [];

  Future<Position> call(LocationSettings s) {
    settings.add(s);
    final answer = this.answer;
    if (answer == null) return Completer<Position>().future;
    if (answer is Position) return Future.value(answer);
    return Future.error(answer);
  }
}

void main() {
  test('the read limit is 15 seconds', () {
    expect(locationReadTimeout, const Duration(seconds: 15));
  });

  group('approximate reading (Garage Finder, unchanged)', () {
    test('asks for low accuracy with the given limit', () async {
      final reader = _Reader(_position());
      final here = await GeolocatorDeviceLocation(readPosition: reader.call)
          .current(timeout: const Duration(seconds: 15));
      expect(here.latitude, 32.7922);
      expect(here.longitude, 35.5312);
      expect(reader.settings.single.accuracy, LocationAccuracy.low);
      expect(reader.settings.single.timeLimit, const Duration(seconds: 15));
    });

    test('a failure becomes LocationUnavailableException', () async {
      final location = GeolocatorDeviceLocation(
        readPosition: _Reader(TimeoutException('late')).call,
      );
      await expectLater(
        location.current(timeout: const Duration(seconds: 15)),
        throwsA(isA<LocationUnavailableException>()),
      );
    });
  });

  group('precise reading (Find My Car)', () {
    test('asks for the best accuracy with a 15 second limit by default and '
        'returns the reported accuracy', () async {
      final reader = _Reader(_position(accuracy: 8.5));
      final fix = await GeolocatorDeviceLocation(readPosition: reader.call)
          .currentPrecise();
      expect(fix.point.latitude, 32.7922);
      expect(fix.point.longitude, 35.5312);
      expect(fix.accuracyMeters, 8.5);
      expect(reader.settings.single.accuracy, LocationAccuracy.best);
      expect(reader.settings.single.timeLimit, locationReadTimeout);
    });

    test('an approximate-only permission gives its large accuracy', () async {
      final fix = await GeolocatorDeviceLocation(
        readPosition: _Reader(_position(accuracy: 1200)).call,
      ).currentPrecise();
      expect(fix.accuracyMeters, 1200);
    });

    for (final none in [0.0, -1.0, double.nan]) {
      test('an accuracy of $none means none was reported', () async {
        final fix = await GeolocatorDeviceLocation(
          readPosition: _Reader(_position(accuracy: none)).call,
        ).currentPrecise();
        expect(fix.accuracyMeters, isNull);
      });
    }

    for (final error in <Object>[
      TimeoutException('plugin limit'),
      const LocationServiceDisabledException(),
      const PermissionDeniedException('denied'),
    ]) {
      test(
        '${error.runtimeType} becomes LocationUnavailableException',
        () async {
          final location = GeolocatorDeviceLocation(
            readPosition: _Reader(error).call,
          );
          await expectLater(
            location.currentPrecise(),
            throwsA(isA<LocationUnavailableException>()),
          );
        },
      );
    }

    test(
      'stops waiting at the limit even when the plugin never answers',
      () async {
        final reader = _Reader(null);
        final location = GeolocatorDeviceLocation(readPosition: reader.call);
        final watch = Stopwatch()..start();
        await expectLater(
          location.currentPrecise(timeout: const Duration(milliseconds: 50)),
          throwsA(isA<LocationUnavailableException>()),
        );
        expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
        expect(
          reader.settings.single.timeLimit,
          const Duration(milliseconds: 50),
        );
      },
    );
  });
}
