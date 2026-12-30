import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/motion.dart';
import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/location/geo_point.dart';
import '../../../shared/widgets/map_parts.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../domain/station.dart';
import '../domain/station_directory.dart';
import 'station_style.dart';
import 'station_texts.dart';

/// The map of FSF-SCR-01: the same stations as the list, close ones grouped
/// under their number (FSF-FR-04). It fills the screen, below the filters
/// and the list; the credit is placed by the screen, above the list.
class StationMap extends StatefulWidget {
  const StationMap({
    super.key,
    required this.results,
    required this.origin,
    required this.showYou,
    required this.selected,
    required this.covered,
    required this.onSelected,
    required this.onUnavailable,
    this.tileProvider,
  });

  /// The nearest first. A new list means new results.
  final List<StationResult> results;

  /// The centre: the user or the chosen town.
  final GeoPoint origin;

  /// Whether [origin] is the user's location.
  final bool showYou;
  final Station? selected;

  /// What lies over the map's edges now or, with a station just chosen,
  /// once the list has moved.
  final EdgeInsets Function({required bool afterSelection}) covered;

  /// A marker was chosen.
  final ValueChanged<Station> onSelected;

  /// The background cannot be loaded (offline, or the tile server refused).
  final VoidCallback onUnavailable;

  /// Where tiles come from; OpenStreetMap over the network by default
  /// (replaced in tests).
  final TileProvider? tileProvider;

  @override
  State<StationMap> createState() => StationMapState();
}

class StationMapState extends State<StationMap>
    with SingleTickerProviderStateMixin {
  /// Tiles that must fail in a row before the map counts as unavailable:
  /// a single one may be missing on a working connection.
  static const int _failuresInARow = 3;

  /// Close enough to see the streets around a station chosen in the list.
  static const double _stationZoom = 15;

  final MapController _controller = MapController();
  late final AnimationController _flight = AnimationController(
    vsync: this,
    duration: AppMotion.value,
  )..addListener(_onFlight);
  LatLngTween? _centre;
  Tween<double>? _zoom;
  bool _ready = false;
  int _failures = 0;
  final Set<TileCoordinates> _loadedTiles = {};

  /// Kept until the results change, so the groups are not worked out again
  /// for every selection.
  late List<Marker> _markers = _buildMarkers();

  List<Marker> _buildMarkers() => [
    for (final (:station, metres: _) in widget.results) _StationMarker(station),
  ];

  Station? _chosenHere;

  /// Shows the user or the town again, with the nearest stations.
  void recenter() {
    if (!_ready) return;
    final target = _fit().fit(_controller.camera);
    _flyTo(target.center, target.zoom);
  }

  @override
  void didUpdateWidget(StationMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selected = widget.selected;
    if (!identical(oldWidget.results, widget.results)) {
      _markers = _buildMarkers();
      _afterFrame(recenter);
    } else if (selected != null && selected != oldWidget.selected) {
      _afterFrame(() => _show(selected));
    }
  }

  void _afterFrame(VoidCallback move) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _ready) move();
      });

  /// Brings [station] to the middle of the part of the map that stays
  /// visible. One chosen on the map stays where it is when it is in view.
  void _show(Station station) {
    final camera = _controller.camera;
    final covered = _roomFor(
      widget.covered(afterSelection: true),
      camera.nonRotatedSize,
    );
    final visible = covered.deflateRect(Offset.zero & camera.nonRotatedSize);
    final point = station.location.latLng;
    final chosenHere = _chosenHere == station;
    _chosenHere = null;
    if (chosenHere &&
        visible.deflate(24).contains(camera.latLngToScreenOffset(point))) {
      return;
    }
    final zoom = chosenHere ? camera.zoom : math.max(camera.zoom, _stationZoom);
    final shift = camera.nonRotatedSize.center(Offset.zero) - visible.center;
    _flyTo(
      camera.unprojectAtZoom(camera.projectAtZoom(point, zoom) + shift, zoom),
      zoom,
    );
  }

  void _flyTo(LatLng centre, double zoom) {
    if (AppMotion.isReduced(context)) {
      _controller.move(centre, zoom);
      return;
    }
    final camera = _controller.camera;
    _centre = LatLngTween(begin: camera.center, end: centre);
    _zoom = Tween(begin: camera.zoom, end: zoom);
    _flight.forward(from: 0);
  }

  void _onFlight() {
    final t = Curves.easeInOutCubic.transform(_flight.value);
    _controller.move(_centre!.transform(t), _zoom!.transform(t));
  }

  /// [covered], but on a very low screen never the whole height.
  static EdgeInsets _roomFor(EdgeInsets covered, Size size) {
    const least = 96.0;
    final most = math.max(0.0, size.height - least);
    if (covered.vertical <= most) return covered;
    final scale = most / covered.vertical;
    return covered.copyWith(
      top: covered.top * scale,
      bottom: covered.bottom * scale,
    );
  }

  EdgeInsets _padding(Size size) =>
      _roomFor(widget.covered(afterSelection: false), size) +
      const EdgeInsets.symmetric(horizontal: 40, vertical: 24);

  /// Keeps the origin in the middle, with the nearest stations around it.
  CameraFit _fit() {
    final origin = widget.origin;
    final size = _ready
        ? _controller.camera.nonRotatedSize
        : MediaQuery.sizeOf(context);
    return CameraFit.coordinates(
      coordinates: [
        origin.latLng,
        for (final (:station, metres: _) in widget.results.take(3)) ...[
          station.location.latLng,
          LatLng(
            2 * origin.latitude - station.location.latitude,
            2 * origin.longitude - station.location.longitude,
          ),
        ],
      ],
      padding: _padding(size),
      maxZoom: 14,
    );
  }

  void _onTileError(TileImage tile, Object error, StackTrace? stackTrace) {
    if (++_failures != _failuresInARow) return;
    // Called while tiles are loading, possibly during a frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onUnavailable();
    });
  }

  Widget _tile(BuildContext context, Widget child, TileImage tile) {
    if (tile.loadFinishedAt != null &&
        !tile.loadError &&
        _loadedTiles.add(tile.coordinates)) {
      _failures = 0;
    }
    return child;
  }

  @override
  void dispose() {
    _flight.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    final selected = widget.selected;
    final tiles = TileLayer(
      urlTemplate: OsmTiles.url,
      userAgentPackageName: OsmTiles.userAgentPackageName,
      tileProvider: widget.tileProvider,
      tileBuilder: _tile,
      errorTileCallback: _onTileError,
    );
    return Semantics(
      label: l10n.stationMapLabel,
      container: true,
      child: FlutterMap(
        key: const Key('station.map'),
        mapController: _controller,
        options: MapOptions(
          initialCameraFit: _fit(),
          maxZoom: 18,
          backgroundColor: isDark
              ? scheme.surfaceContainerHigh
              : const Color(0xFFE9ECEF),
          interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
          ),
          onMapReady: () => _ready = true,
          // The user's own movement ends the app's.
          onPointerDown: (_, _) => _flight.stop(),
        ),
        children: [
          if (isDark)
            ColorFiltered(colorFilter: _darkTiles, child: tiles)
          else
            tiles,
          if (widget.showYou)
            MarkerLayer(
              markers: [
                // No key on a Marker: zoomed out to the whole world, the
                // layer draws it more than once.
                Marker(
                  point: widget.origin.latLng,
                  width: 36,
                  height: 36,
                  child: Semantics(
                    key: const Key('station.you'),
                    container: true,
                    label: l10n.parkingMarkerYou,
                    child: const YouDot(size: 18, halo: true),
                  ),
                ),
              ],
            ),
          MarkerClusterLayerWidget(
            options: MarkerClusterLayerOptions(
              markers: _markers,
              // The size to touch; the drawn circle is smaller.
              size: const Size.square(AppSizes.minTouchTarget),
              maxClusterRadius: 48,
              maxZoom: 18,
              padding: _padding(MediaQuery.sizeOf(context)),
              showPolygon: false,
              centerMarkerOnClick: false,
              animationsOptions: _clusterMotion(context),
              onMarkerTap: (marker) {
                final station = (marker as _StationMarker).station;
                AppHaptics.select();
                _chosenHere = station;
                widget.onSelected(station);
              },
              builder: (context, markers) => _Group(
                count: markers.length,
                kinds: {
                  for (final marker in markers)
                    (marker as _StationMarker).station.kind,
                },
              ),
            ),
          ),
          // Above the groups, so the chosen station is always visible.
          if (selected != null)
            IgnorePointer(
              child: MarkerLayer(
                markers: [
                  Marker(
                    point: selected.location.latLng,
                    width: AppSizes.minTouchTarget,
                    height: AppSizes.minTouchTarget,
                    child: ExcludeSemantics(
                      key: const Key('station.selectedMarker'),
                      child: _SelectedBadge(
                        key: ValueKey(selected),
                        kind: selected.kind,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static AnimationsOptions _clusterMotion(BuildContext context) {
    final duration = AppMotion.of(context, AppMotion.theme);
    return AnimationsOptions(
      zoom: duration,
      fitBound: AppMotion.of(context, AppMotion.value),
      centerMarker: duration,
      spiderfy: duration,
      fitBoundCurves: Curves.easeInOutCubic,
      clusterExpandCurve: AppMotion.enter,
      clusterCollapseCurve: AppMotion.enter,
      fadeInCurve: AppMotion.enter,
      fadeOutCurve: AppMotion.enter,
    );
  }

  /// OpenStreetMap's light tiles in the dark theme: brightness turned over,
  /// in CarCare's navy greys.
  static const ColorFilter _darkTiles = ColorFilter.matrix([
    -0.16, -0.54, -0.05, 0, 201, //
    -0.17, -0.57, -0.06, 0, 219, //
    -0.20, -0.68, -0.07, 0, 266, //
    0, 0, 0, 1, 0,
  ]);
}

class _StationMarker extends Marker {
  _StationMarker(this.station)
    : super(
        point: station.location.latLng,
        width: AppSizes.minTouchTarget,
        height: AppSizes.minTouchTarget,
        child: _MarkerButton(station),
      );

  final Station station;
}

class _MarkerButton extends StatelessWidget {
  _MarkerButton(this.station)
    : super(key: Key('station.marker.${station.kind.name}.${station.id}'));

  final Station station;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Not a container: joins the tap action that the cluster layer adds.
    return Semantics(
      button: true,
      label:
          '${l10n.stationKind(station.kind)}: ${isolated(station.name)}, '
          '${l10n.stationCompany(station)}',
      child: Center(child: _Badge(kind: station.kind, size: 28, iconSize: 16)),
    );
  }
}

/// A blue circle for fuel and a teal square for charging.
class _Badge extends StatelessWidget {
  const _Badge({
    required this.kind,
    required this.size,
    required this.iconSize,
  });

  final StationKind kind;
  final double size;
  final double iconSize;

  static BorderRadius radiusOf(StationKind kind, double size) =>
      BorderRadius.circular(kind == StationKind.fuel ? size / 2 : size * 0.28);

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: kind.marker,
      borderRadius: radiusOf(kind, size),
      border: Border.all(color: BrandColors.white, width: 1.5),
      boxShadow: const [
        BoxShadow(blurRadius: 3, offset: Offset(0, 1), color: stationShadow),
      ],
    ),
    child: Icon(kind.icon, size: iconSize, color: BrandColors.white),
  );
}

/// The chosen station: larger, in a dark ring (light on the dark map). It
/// grows out of its marker.
class _SelectedBadge extends StatelessWidget {
  const _SelectedBadge({super.key, required this.kind});

  final StationKind kind;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: AppMotion.isReduced(context) ? 1 : 0.6, end: 1),
      duration: AppMotion.of(context, AppMotion.standard),
      curve: AppMotion.pop,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: isDark ? BrandColors.white : BrandColors.midnightNavy,
            borderRadius: _Badge.radiusOf(kind, 44),
          ),
          child: Padding(
            padding: const EdgeInsets.all(2.5),
            child: _Badge(kind: kind, size: 39, iconSize: 22),
          ),
        ),
      ),
    );
  }
}

/// Several stations close together, with their number. Its colour is the
/// kind's, or neutral for both kinds.
class _Group extends StatelessWidget {
  const _Group({required this.count, required this.kinds});

  final int count;
  final Set<StationKind> kinds;

  /// Larger for more stations, and smaller on a map of a wide area, where
  /// there are many groups.
  static double sizeFor(int count, double zoom) {
    final byCount = switch (count) {
      < 10 => 28.0,
      < 50 => 32.0,
      < 200 => 36.0,
      _ => 40.0,
    };
    return zoom < 9.5 ? math.max(28, byCount - 4) : byCount;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: AppLocalizations.of(context).stationCluster(count),
      excludeSemantics: true,
      child: Center(
        child: AnimatedContainer(
          duration: AppMotion.of(context, AppMotion.standard),
          curve: AppMotion.enter,
          width: sizeFor(count, MapCamera.of(context).zoom),
          height: sizeFor(count, MapCamera.of(context).zoom),
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: scheme.surface,
            shape: BoxShape.circle,
            border: Border.all(
              color: kinds.length == 1
                  ? kinds.single.accent(scheme)
                  : scheme.onSurfaceVariant,
              width: 1.5,
            ),
            boxShadow: const [
              BoxShadow(
                blurRadius: 3,
                offset: Offset(0, 1),
                color: stationShadow,
              ),
            ],
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$count',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: scheme.onSurface,
                fontWeight: AppFontWeights.strong,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
