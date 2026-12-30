import '../../../shared/location/geo_point.dart';
import '../../../shared/location/town.dart';
import 'station.dart';

/// A station with its distance in a straight line, in metres.
typedef StationResult = ({Station station, double metres});

/// The copies of the two datasets that ship with the app (FSF-FR-02).
class StationDirectory {
  const StationDirectory({
    required this.fuelDate,
    required this.chargingDate,
    required this.towns,
    required this.stations,
  });

  /// The date of each dataset.
  final DateTime fuelDate;
  final DateTime chargingDate;

  /// Places the user can choose instead of "near me" (FSF-FR-12).
  final List<Town> towns;
  final List<Station> stations;

  /// The companies of [kinds], the one with the most stations first
  /// (FSF-FR-08).
  List<String> companies(Set<StationKind> kinds) {
    final counts = <String, int>{};
    for (final station in stations) {
      if (!kinds.contains(station.kind)) continue;
      counts.update(station.company, (n) => n + 1, ifAbsent: () => 1);
    }
    return counts.keys.toList()..sort((a, b) {
      final byCount = counts[b]!.compareTo(counts[a]!);
      return byCount != 0 ? byCount : a.compareTo(b);
    });
  }

  /// The stations of [kinds], the nearest to [from] first (FSF-FR-05).
  ///
  /// [companies] limits them when it is not empty. [fastOnly] leaves out
  /// charging sites without a fast point and never a fuel station
  /// (FSF-FR-09).
  List<StationResult> near(
    GeoPoint from, {
    required Set<StationKind> kinds,
    Set<String> companies = const {},
    bool fastOnly = false,
  }) =>
      [
        for (final station in stations)
          if (kinds.contains(station.kind) &&
              (companies.isEmpty || companies.contains(station.company)) &&
              (!fastOnly ||
                  station.kind == StationKind.fuel ||
                  station.fastPoints > 0))
            (station: station, metres: from.distanceTo(station.location)),
      ]..sort((a, b) {
        final byDistance = a.metres.compareTo(b.metres);
        if (byDistance != 0) return byDistance;
        final byName = a.station.name.compareTo(b.station.name);
        return byName != 0 ? byName : a.station.id.compareTo(b.station.id);
      });
}

/// Reads the [StationDirectory]. Throws a [FormatException] or a
/// `FlutterError` when the file cannot be read.
abstract interface class StationDirectorySource {
  Future<StationDirectory> load();
}
