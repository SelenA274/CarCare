import '../../../shared/links/link_opener.dart';
import '../../../shared/location/device_location.dart';
import '../../../shared/location/geo_point.dart';
import '../../../shared/location/nearby_controller.dart';
import '../../vehicles/domain/vehicle.dart';
import '../domain/station.dart';
import '../domain/station_directory.dart';

/// What the Fuel Station Finder needs from the device.
class StationFinderServices {
  const StationFinderServices({
    required this.directory,
    required this.location,
    required this.links,
  });

  final StationDirectorySource directory;
  final DeviceLocation location;
  final LinkOpener links;
}

/// The kinds shown when the screen opens, for the selected vehicle; both
/// without one (FSF-FR-03).
Set<StationKind> stationKindsFor(VehicleType? vehicle) => switch (vehicle) {
  VehicleType.petrol ||
  VehicleType.diesel ||
  VehicleType.hybrid => const {StationKind.fuel},
  VehicleType.electric => const {StationKind.charging},
  VehicleType.plugInHybrid ||
  null => const {StationKind.fuel, StationKind.charging},
};

/// State of the station map and list (FSF-SCR-01).
class StationFinderController extends NearbyController {
  StationFinderController(this._services, {VehicleType? vehicle})
    : _kinds = stationKindsFor(vehicle),
      super(_services.location);

  final StationFinderServices _services;

  StationDirectory? _directory;
  StationDirectory? get directory => _directory;

  Set<StationKind> _kinds;
  Set<StationKind> get kinds => _kinds;

  /// The chosen companies; empty means all of them.
  Set<String> _companies = const {};
  Set<String> get companies => _companies;

  bool _fastOnly = false;
  bool get fastOnly => _fastOnly;

  /// Every match, the nearest first. The map and the list show the same.
  List<StationResult> _results = const [];
  List<StationResult> get results => _results;

  Station? _selected;
  Station? get selected => _selected;

  /// Whether [selected] was chosen on the map: the list then starts with
  /// it, so it is seen wherever it is in the order (FSF-FR-06).
  bool _selectedOnMap = false;
  bool get selectedOnMap => _selectedOnMap;

  /// Where distances are measured from: the town's centre or the user.
  GeoPoint get origin => town?.centre ?? here!;

  bool get isFiltered =>
      _companies.isNotEmpty ||
      (_fastOnly && _kinds.contains(StationKind.charging));

  @override
  Future<void> loadData() async =>
      _directory = await _services.directory.load();

  /// Precise: a station has an exact position.
  @override
  Future<GeoPoint> locate() async =>
      (await location.currentPrecise(timeout: NearbyController.locationTimeout))
          .point;

  /// At least one kind stays chosen (FSF-FR-03). Companies that the new
  /// kinds do not have leave the filter (FSF PRD §6.4).
  void showKinds(Set<StationKind> kinds) {
    if (kinds.isEmpty) return;
    _kinds = Set.unmodifiable(kinds);
    if (_companies.isNotEmpty) {
      _companies = _companies.intersection(
        _directory!.companies(kinds).toSet(),
      );
    }
    refresh();
  }

  void showCompanies(Set<String> companies) {
    _companies = Set.unmodifiable(companies);
    refresh();
  }

  void showFastOnly(bool value) {
    _fastOnly = value;
    refresh();
  }

  void clearFilter() {
    _companies = const {};
    _fastOnly = false;
    refresh();
  }

  void select(Station station, {required bool onMap}) {
    _selected = station;
    _selectedOnMap = onMap;
    notifyListeners();
  }

  @override
  void updateResults() {
    _results = _directory!.near(
      origin,
      kinds: _kinds,
      companies: _companies,
      fastOnly: _fastOnly,
    );
    if (!_results.any((r) => r.station == _selected)) _selected = null;
  }
}
