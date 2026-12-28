import '../../../shared/location/geo_point.dart';
import 'repair_shop.dart';

/// A business in the "near me" list with its approximate distance.
typedef ShopResult = ({RepairShop shop, double? metres});

/// The copy of the dataset that ships with the app (GRF-FR-02).
class GarageDirectory {
  GarageDirectory({required this.date, required List<RepairShop> shops})
    : shops = List.unmodifiable(
        // Sorted once: every list keeps this order inside a town.
        [...shops]..sort((a, b) {
          final byName = a.name.compareTo(b.name);
          return byName != 0 ? byName : a.id.compareTo(b.id);
        }),
      );

  /// The day the copy was made.
  final DateTime date;
  final List<RepairShop> shops;

  /// The towns that have a business, by name.
  late final List<Town> towns = {for (final shop in shops) shop.town}.toList()
    ..sort((a, b) => a.name.compareTo(b.name));

  /// Towns whose name contains [query]. Spaces, hyphens and quotation marks
  /// do not matter.
  List<Town> townsMatching(String query) {
    final wanted = _plain(query);
    if (wanted.isEmpty) return towns;
    return [
      for (final town in towns)
        if (_plain(town.name).contains(wanted)) town,
    ];
  }

  static String _plain(String text) =>
      text.replaceAll(RegExp('[\\s\\-–־\'"׳״’().]+'), '');

  /// Businesses of [kind] licensed for at least one of [groups]; all of
  /// them when [groups] is empty (GRF-FR-06). [groups] applies to garages
  /// only (GRF-FR-07).
  Iterable<RepairShop> _matching(ShopKind kind, Set<RepairGroup> groups) =>
      shops.where(
        (shop) =>
            shop.kind == kind &&
            (kind == ShopKind.testCentre ||
                groups.isEmpty ||
                shop.groups.any(groups.contains)),
      );

  /// Businesses in [town], by name (GRF-FR-04).
  List<ShopResult> inTown(
    Town town, {
    required ShopKind kind,
    Set<RepairGroup> groups = const {},
  }) => [
    for (final shop in _matching(kind, groups))
      if (shop.town == town) (shop: shop, metres: null),
  ];

  /// All businesses, by the distance from [from] to their town's centre and
  /// by name inside a town (GRF-FR-03).
  List<ShopResult> near(
    GeoPoint from, {
    required ShopKind kind,
    Set<RepairGroup> groups = const {},
  }) {
    final distances = {
      for (final town in towns) town: from.distanceTo(town.centre),
    };
    final order = [...towns]
      ..sort((a, b) => distances[a]!.compareTo(distances[b]!));
    final byTown = <Town, List<ShopResult>>{};
    for (final shop in _matching(kind, groups)) {
      (byTown[shop.town] ??= []).add((
        shop: shop,
        metres: distances[shop.town],
      ));
    }
    return [for (final town in order) ...?byTown[town]];
  }
}

/// Reads the [GarageDirectory]. Throws a [FormatException] or a
/// `FlutterError` when the file cannot be read.
abstract interface class GarageDirectorySource {
  Future<GarageDirectory> load();
}
