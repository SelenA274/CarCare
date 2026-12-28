import 'package:flutter/foundation.dart';

import '../../../shared/links/link_opener.dart';
import '../../../shared/location/device_location.dart';
import '../../../shared/location/geo_point.dart';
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

/// What the list shows now.
enum FinderPhase {
  loading,

  /// The bundled file could not be read.
  loadFailed,

  /// Explains why the location is needed, before the system asks.
  explainLocation,

  /// Denied or turned off: choose a town, or change it in the settings.
  locationBlocked,

  /// No location within [GarageFinderController.locationTimeout].
  locationTimedOut,
  results,
}

/// State of the garage list (GRF-SCR-01). The user's location is kept in
/// memory while the screen is open, and nowhere else (GRF-FR-15).
class GarageFinderController extends ChangeNotifier {
  GarageFinderController(this._services);

  /// Main PRD NFR-11.
  static const Duration locationTimeout = Duration(seconds: 15);

  final GarageFinderServices _services;

  GarageDirectory? _directory;
  GarageDirectory? get directory => _directory;

  FinderPhase _phase = FinderPhase.loading;
  FinderPhase get phase => _phase;

  ShopKind _kind = ShopKind.garage;
  ShopKind get kind => _kind;

  Set<RepairGroup> _groups = const {};
  Set<RepairGroup> get groups => _groups;

  /// The chosen town; `null` is "near me".
  Town? _town;
  Town? get town => _town;

  List<ShopResult> _results = const [];
  List<ShopResult> get results => _results;

  GeoPoint? _here;
  LocationAccess _access = LocationAccess.denied;

  /// Changes with every new choice, so an older, slower location request
  /// cannot replace a newer choice.
  int _request = 0;
  bool _disposed = false;

  Future<void> start() async {
    _show(FinderPhase.loading);
    try {
      _directory = await _services.directory.load();
    } on Object catch (_) {
      _show(FinderPhase.loadFailed);
      return;
    }
    if (_disposed) return;
    await showNearMe();
  }

  /// "Near me". Explains first when permission is still missing.
  Future<void> showNearMe() async {
    _town = null;
    final request = ++_request;
    _show(FinderPhase.loading);
    final access = await _services.location.access();
    if (request != _request) return;
    await _continueWith(
      access,
      request,
      whenDenied: FinderPhase.explainLocation,
    );
  }

  /// After the explanation: the system's own question.
  Future<void> allowLocation() async {
    final request = ++_request;
    final access = await _services.location.requestAccess();
    if (request != _request) return;
    await _continueWith(
      access,
      request,
      whenDenied: FinderPhase.locationBlocked,
    );
  }

  Future<void> _continueWith(
    LocationAccess access,
    int request, {
    required FinderPhase whenDenied,
  }) async {
    _access = access;
    switch (access) {
      case LocationAccess.denied:
        return _show(whenDenied);
      case LocationAccess.deniedForever:
      case LocationAccess.servicesOff:
        return _show(FinderPhase.locationBlocked);
      case LocationAccess.granted:
    }
    _show(FinderPhase.loading);
    try {
      final here = await _services.location.current(timeout: locationTimeout);
      if (request != _request) return;
      _here = here;
      _showResults();
    } on LocationUnavailableException {
      if (request == _request) _show(FinderPhase.locationTimedOut);
    }
  }

  /// Whether location is off for the whole device, not only for CarCare.
  bool get isLocationOff => _access == LocationAccess.servicesOff;

  Future<void> openLocationSettings() =>
      _services.location.openSettings(_access);

  /// Back in the app: the user may have allowed the location in the
  /// settings.
  Future<void> onResumed() async {
    if (_phase != FinderPhase.locationBlocked) return;
    final request = _request;
    final access = await _services.location.access();
    if (request != _request || access != LocationAccess.granted) return;
    await showNearMe();
  }

  void showTown(Town town) {
    _request++;
    _town = town;
    _showResults();
  }

  /// Keeps the chosen town (GRF-FR-07).
  void showKind(ShopKind kind) {
    if (kind == _kind) return;
    _kind = kind;
    _refresh();
  }

  void toggleGroup(RepairGroup group) {
    _groups = _groups.contains(group)
        ? _groups.difference({group})
        : {..._groups, group};
    _refresh();
  }

  void clearGroups() {
    _groups = const {};
    _refresh();
  }

  void _refresh() =>
      _phase == FinderPhase.results ? _showResults() : notifyListeners();

  void _showResults() {
    final directory = _directory!;
    final town = _town;
    _results = town == null
        ? directory.near(_here!, kind: _kind, groups: _groups)
        : directory.inTown(town, kind: _kind, groups: _groups);
    _show(FinderPhase.results);
  }

  void _show(FinderPhase phase) {
    if (_disposed) return;
    _phase = phase;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _request++;
    super.dispose();
  }
}
