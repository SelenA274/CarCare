import '../../../shared/location/town.dart';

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

  /// The dataset has no location for a business, so distances are measured
  /// to the centre of its town (GRF-FR-03).
  final Town town;

  /// `null` when the dataset has no valid number.
  final String? phone;

  /// Empty for a test centre.
  final Set<RepairGroup> groups;

  /// The address and the town, as shown in the app.
  String get fullAddress => [?address, town.name].join(', ');
}
