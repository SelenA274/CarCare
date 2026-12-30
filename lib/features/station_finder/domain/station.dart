import '../../../shared/location/geo_point.dart';

enum StationKind { fuel, charging }

/// A public fuel station or an electric charging site (FSF PRD §9.1).
class Station {
  const Station({
    required this.kind,
    required this.id,
    required this.name,
    required this.company,
    required this.address,
    required this.location,
    this.fastPoints = 0,
    this.slowPoints = 0,
  });

  final StationKind kind;

  /// Unique inside [kind].
  final int id;

  /// Complete, as in the dataset: it may say who can use the site
  /// (FSF PRD §6.4).
  final String name;

  /// The fuel company or the operator of the charging site.
  final String company;

  /// As in the dataset; `null` when it has none.
  final String? address;
  final GeoPoint location;

  /// Charging points, for a charging site only (FSF-FR-07).
  final int fastPoints;
  final int slowPoints;
}
