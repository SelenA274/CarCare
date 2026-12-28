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

/// Reads the device's location while the app is in use (main PRD §12).
/// The location is returned to the caller only: nothing is stored, logged
/// or sent.
abstract interface class DeviceLocation {
  /// The current access, without asking the user.
  Future<LocationAccess> access();

  /// Asks the user for permission when the system allows asking.
  Future<LocationAccess> requestAccess();

  /// The approximate current location. Throws a
  /// [LocationUnavailableException] after [timeout].
  Future<GeoPoint> current({required Duration timeout});

  /// Opens the settings page that can change [access].
  Future<void> openSettings(LocationAccess access);
}

/// [DeviceLocation] of the phone.
class GeolocatorDeviceLocation implements DeviceLocation {
  const GeolocatorDeviceLocation();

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
      final position = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: timeout,
        ),
      );
      return GeoPoint(position.latitude, position.longitude);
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
