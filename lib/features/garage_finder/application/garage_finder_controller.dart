import '../../../shared/links/link_opener.dart';
import '../../../shared/location/device_location.dart';
import '../../../shared/location/geo_point.dart';
import '../../../shared/location/nearby_controller.dart';
import '../domain/garage_directory.dart';
import '../domain/repair_shop.dart';

/// What the Garage Finder needs from the device.
class GarageFinderServices {
  const GarageFinderServices({
    required this.directory,
    required this.location,
    required this.links,
  });

  final GarageDirectorySource directory;
  final DeviceLocation location;
  final LinkOpener links;
}

/// State of the garage list (GRF-SCR-01).
class GarageFinderController extends NearbyController {
  GarageFinderController(this._services) : super(_services.location);

  final GarageFinderServices _services;

  GarageDirectory? _directory;
  GarageDirectory? get directory => _directory;

  ShopKind _kind = ShopKind.garage;
  ShopKind get kind => _kind;

  Set<RepairGroup> _groups = const {};
  Set<RepairGroup> get groups => _groups;

  List<ShopResult> _results = const [];
  List<ShopResult> get results => _results;

  @override
  Future<void> loadData() async =>
      _directory = await _services.directory.load();

  /// Approximate: the distance is to the centre of a town (GRF D1).
  @override
  Future<GeoPoint> locate() =>
      location.current(timeout: NearbyController.locationTimeout);

  /// Keeps the chosen town (GRF-FR-07).
  void showKind(ShopKind kind) {
    if (kind == _kind) return;
    _kind = kind;
    refresh();
  }

  void toggleGroup(RepairGroup group) {
    _groups = _groups.contains(group)
        ? _groups.difference({group})
        : {..._groups, group};
    refresh();
  }

  void clearGroups() {
    _groups = const {};
    refresh();
  }

  @override
  void updateResults() {
    final directory = _directory!;
    final town = this.town;
    _results = town == null
        ? directory.near(here!, kind: _kind, groups: _groups)
        : directory.inTown(town, kind: _kind, groups: _groups);
  }
}
