import 'dart:async';

import 'package:geolocator/geolocator.dart';

import 'geo_point.dart';

/// Whether the app may read the device's location now.
enum LocationAccess {
  granted,

  /// Not allowed; asking shows the system's dialog.
  denied,

  /// Not allowed, and only the device settings can change it.
  deniedForever,

  /// Location is turned off for the whole device.
  servicesOff,
}

/// The device did not give a location in time.
class LocationUnavailableException implements Exception {
  const LocationUnavailableException();
}

/// How long one location reading may take before the user is offered a
/// retry (main PRD §12, FMC-FR-04).
const Duration locationReadTimeout = Duration(seconds: 15);

/// A precise reading of the device's location (Find My Car).
class LocationFix {
  const LocationFix({required this.point, this.accuracyMeters});

  final GeoPoint point;

  /// The accuracy the device reports, in metres: the true location is
  /// probably within this distance of [point]. `null` when the device gives
  /// none. An approximate-only permission gives a large value.
  final double? accuracyMeters;
}

/// Reads the device's location while the app is in use (main PRD §12).
/// The location is returned to the caller only: nothing is stored, logged
/// or sent.
abstract interface class DeviceLocation {
  /// The current access, without asking the user.
  Future<LocationAccess> access();

  /// Asks the user for permission when the system allows asking.
  Future<LocationAccess> requestAccess();

  /// The approximate current location (Garage Finder). Throws a
  /// [LocationUnavailableException] after [timeout].
  Future<GeoPoint> current({required Duration timeout});

  /// The precise current location with its accuracy (Find My Car). When the
  /// user allowed only an approximate location, that location is returned,
  /// with its larger accuracy. Throws a [LocationUnavailableException] after
  /// [timeout].
  Future<LocationFix> currentPrecise({Duration timeout = locationReadTimeout});

  /// Opens the settings page that can change [access].
  Future<void> openSettings(LocationAccess access);
}

/// Reads one position with [settings] (the plugin; replaced in tests).
typedef PositionReader = Future<Position> Function(LocationSettings settings);

/// [DeviceLocation] of the phone.
class GeolocatorDeviceLocation implements DeviceLocation {
  const GeolocatorDeviceLocation({this._readPosition = _readFromDevice});

  final PositionReader _readPosition;

  static Future<Position> _readFromDevice(LocationSettings settings) =>
      Geolocator.getCurrentPosition(locationSettings: settings);

  @override
  Future<LocationAccess> access() async =>
      await Geolocator.isLocationServiceEnabled()
      ? _access(await Geolocator.checkPermission())
      : LocationAccess.servicesOff;

  @override
  Future<LocationAccess> requestAccess() async =>
      await Geolocator.isLocationServiceEnabled()
      ? _access(await Geolocator.requestPermission())
      : LocationAccess.servicesOff;

  static LocationAccess _access(LocationPermission permission) =>
      switch (permission) {
        LocationPermission.always ||
        LocationPermission.whileInUse => LocationAccess.granted,
        LocationPermission.deniedForever => LocationAccess.deniedForever,
        LocationPermission.denied ||
        LocationPermission.unableToDetermine => LocationAccess.denied,
      };

  @override
  Future<GeoPoint> current({required Duration timeout}) async {
    try {
      // On Android an approximate location comes from Google's "Location
      // Accuracy" and not from GPS. When it is off, the plugin shows
      // Google's dialog that offers to turn it on.
      final position = await _readPosition(
        LocationSettings(accuracy: LocationAccuracy.low, timeLimit: timeout),
      );
      return GeoPoint(position.latitude, position.longitude);
    } on Exception {
      throw const LocationUnavailableException();
    }
  }

  @override
  Future<LocationFix> currentPrecise({
    Duration timeout = locationReadTimeout,
  }) async {
    try {
      // The plugin's own limit may not end the wait when the location
      // service stops answering, so the limit is also applied here.
      final position = await _readPosition(
        LocationSettings(accuracy: LocationAccuracy.best, timeLimit: timeout),
      ).timeout(timeout);
      final accuracy = position.accuracy;
      return LocationFix(
        point: GeoPoint(position.latitude, position.longitude),
        // 0 (or less) means that the platform did not report one.
        accuracyMeters: accuracy.isFinite && accuracy > 0 ? accuracy : null,
      );
    } on Exception {
      throw const LocationUnavailableException();
    }
  }

  @override
  Future<void> openSettings(LocationAccess access) async {
    if (access == LocationAccess.servicesOff) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }
}
