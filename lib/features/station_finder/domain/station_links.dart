import 'station.dart';

/// Links that open a station in another app (FSF-FR-10, FSF-FR-11). Each
/// one opens in the browser when the app is not installed; none needs an
/// API key.
extension StationLinks on Station {
  String get _position => '${location.latitude},${location.longitude}';

  /// Navigation to the station's position.
  Uri get wazeUri =>
      Uri.https('waze.com', '/ul', {'ll': _position, 'navigate': 'yes'});

  /// Navigation to the station's position.
  Uri get googleMapsRouteUri => Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    'destination': _position,
  });

  /// A search by name, company and address, for ratings and opening hours.
  Uri get googleMapsSearchUri => Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': [name, company, ?address].join(', '),
  });
}
