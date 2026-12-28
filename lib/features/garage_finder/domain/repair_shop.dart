import '../../../shared/location/geo_point.dart';

/// What a business in the Ministry of Transport's dataset is licensed as.
/// The order is the order used in assets/data/garages.json.
enum ShopKind { garage, testCentre }

/// The eight repair groups (GRF PRD §9.2). The order is the bit order used
/// in assets/data/garages.json (tool/build_garages.dart).
enum RepairGroup {
  mechanics,
  electrics,
  bodyAndPaint,
  tyres,
  suspensionAndBrakes,
  airConditioning,
  hybridAndElectric,
  vehicleChecks,
}

/// A town with its centre. The dataset has no location for a business, so
/// distances are measured to the town centre (GRF-FR-03).
class Town {
  const Town({required this.name, required this.centre});

  /// In Hebrew, as in the dataset.
  final String name;
  final GeoPoint centre;
}

/// An authorised garage or a vehicle test centre.
class RepairShop {
  const RepairShop({
    required this.id,
    required this.name,
    required this.kind,
    required this.address,
    required this.town,
    required this.phone,
    required this.groups,
  });

  final int id;

  /// In Hebrew, as in the dataset.
  final String name;
  final ShopKind kind;

  /// `null` when the dataset has none: the town alone is then shown.
  final String? address;
  final Town town;

  /// `null` when the dataset has no valid number.
  final String? phone;

  /// Empty for a test centre.
  final Set<RepairGroup> groups;

  /// The address and the town, as shown in the app.
  String get fullAddress => [?address, town.name].join(', ');
}
