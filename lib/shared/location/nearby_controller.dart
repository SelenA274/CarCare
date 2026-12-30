import 'package:flutter/foundation.dart';

import 'device_location.dart';
import 'geo_point.dart';
import 'town.dart';

/// What a list of places shows now.
enum FinderPhase {
  loading,

  /// The bundled file could not be read.
  loadFailed,

  /// Explains why the location is needed, before the system asks.
  explainLocation,

  /// Denied or turned off: choose a town, or change it in the settings.
  locationBlocked,

  /// No location within [NearbyController.locationTimeout].
  locationTimedOut,
  results,
}

/// State of a list of places near the user or a town: Garage Finder and
/// Fuel Station Finder. The user's location is kept in memory while the
/// screen is open, and nowhere else (GRF-FR-15, FSF-FR-15).
abstract class NearbyController extends ChangeNotifier {
  NearbyController(this.location);

  /// Main PRD NFR-11.
  static const Duration locationTimeout = locationReadTimeout;

  @protected
  final DeviceLocation location;

  FinderPhase _phase = FinderPhase.loading;
  FinderPhase get phase => _phase;

  /// The chosen town; `null` is "near me".
  Town? _town;
  Town? get town => _town;

  /// The user's location, once it was read.
  @protected
  GeoPoint? here;
  LocationAccess _access = LocationAccess.denied;

  /// Changes with every new choice, so an older, slower location request
  /// cannot replace a newer choice.
  int _request = 0;
  bool _disposed = false;

  /// Reads the bundled file.
  @protected
  Future<void> loadData();

  /// Reads the location, as exact as the feature needs. Throws a
  /// [LocationUnavailableException] after [locationTimeout].
  @protected
  Future<GeoPoint> locate();

  /// Works out the results for [town], or for [here] without one.
  @protected
  void updateResults();

  Future<void> start() async {
    _show(FinderPhase.loading);
    try {
      await loadData();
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
    final access = await location.access();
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
    final access = await location.requestAccess();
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
      final found = await locate();
      if (request != _request) return;
      here = found;
      _showResults();
    } on LocationUnavailableException {
      if (request == _request) _show(FinderPhase.locationTimedOut);
    }
  }

  /// Whether location is off for the whole device, not only for CarCare.
  bool get isLocationOff => _access == LocationAccess.servicesOff;

  Future<void> openLocationSettings() => location.openSettings(_access);

  /// Back in the app: the user may have allowed the location in the
  /// settings.
  Future<void> onResumed() async {
    if (_phase != FinderPhase.locationBlocked) return;
    final request = _request;
    final access = await location.access();
    if (request != _request || access != LocationAccess.granted) return;
    await showNearMe();
  }

  void showTown(Town town) {
    _request++;
    _town = town;
    _showResults();
  }

  /// After a change of a filter.
  @protected
  void refresh() =>
      _phase == FinderPhase.results ? _showResults() : notifyListeners();

  void _showResults() {
    updateResults();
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
