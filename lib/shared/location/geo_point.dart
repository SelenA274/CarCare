import 'dart:math';

/// A place on the map, in degrees (WGS84).
class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  /// The distance to [other] in a straight line, in metres.
  double distanceTo(GeoPoint other) {
    const earthRadius = 6371000.0;
    double radians(double degrees) => degrees * pi / 180;
    final dLat = radians(other.latitude - latitude);
    final dLon = radians(other.longitude - longitude);
    final a =
        pow(sin(dLat / 2), 2) +
        cos(radians(latitude)) *
            cos(radians(other.latitude)) *
            pow(sin(dLon / 2), 2);
    return earthRadius * 2 * asin(min(1, sqrt(a)));
  }
}
