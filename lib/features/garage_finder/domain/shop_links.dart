import 'repair_shop.dart';

/// Links that open a business in another app (GRF-FR-11, GRF-FR-12). Each
/// one opens in the browser when the app is not installed; none needs an
/// API key.
extension ShopLinks on RepairShop {
  /// "ת.ד. 361" in the spellings of the dataset. The number is required, so
  /// "ת.דלק" (a fuel station) stays.
  static final RegExp _postBox = RegExp(
    r'''(?<![א-ת])ת[.\s"'`״׳,]{0,3}ד(?![א-ת])[.\s"'`״׳:,\-]{0,4}\d+''',
  );

  /// The address and town without a PO box: it is where mail arrives, not
  /// where the business is. The app itself shows the full address.
  String get mapAddress {
    final street = (address ?? '')
        .replaceAll(_postBox, ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'( ?,)+'), ',')
        .replaceAll(RegExp(r'^[\s,.\-]+|[\s,\-]+$'), '');
    return [if (street.isNotEmpty) street, town.name].join(', ');
  }

  /// Navigation to the address and town.
  Uri get wazeUri =>
      Uri.https('waze.com', '/ul', {'q': mapAddress, 'navigate': 'yes'});

  /// Navigation to the address and town.
  Uri get googleMapsRouteUri => Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    'destination': mapAddress,
  });

  /// A search by name, address and town, for ratings and opening hours.
  Uri get googleMapsSearchUri => Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': '$name, $mapAddress',
  });
}
