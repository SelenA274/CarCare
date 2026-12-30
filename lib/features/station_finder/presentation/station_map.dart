import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/location/geo_point.dart';
import '../../../shared/widgets/map_parts.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../domain/station.dart';
import '../domain/station_directory.dart';
import 'station_texts.dart';

/// The map of FSF-SCR-01: the same stations as the list, close ones grouped
/// under their number (FSF-FR-04).
class StationMap extends StatefulWidget {
  const StationMap({
    super.key,
    required this.results,
    required this.origin,
    required this.showYou,
    required this.selected,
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

  /// A marker was chosen.
  final ValueChanged<Station> onSelected;

  /// The background cannot be loaded (offline, or the tile server refused).
  final VoidCallback onUnavailable;

  /// Where tiles come from; OpenStreetMap over the network by default
  /// (replaced in tests).
  final TileProvider? tileProvider;

  @override
  State<StationMap> createState() => _StationMapState();
}

class _StationMapState extends State<StationMap> {
  /// Tiles that must fail in a row before the map counts as unavailable:
  /// a single one may be missing on a working connection.
  static const int _failuresInARow = 3;

  /// Close enough to see the streets around a station chosen in the list.
  static const double _stationZoom = 15;

  final MapController _controller = MapController();
  bool _ready = false;
  int _failures = 0;
  final Set<TileCoordinates> _loadedTiles = {};

  /// Kept until the results change, so the groups are not worked out again
  /// for every selection.
  late List<Marker> _markers = _buildMarkers();

  List<Marker> _buildMarkers() => [
    for (final (:station, metres: _) in widget.results) _StationMarker(station),
  ];

  @override
  void didUpdateWidget(StationMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selected = widget.selected;
    if (!identical(oldWidget.results, widget.results)) {
      _markers = _buildMarkers();
      _afterFrame(() => _controller.fitCamera(_fit()));
    } else if (selected != null && selected != oldWidget.selected) {
      _afterFrame(() {
        final camera = _controller.camera;
        final point = selected.location.latLng;
        // Chosen on the map: it is already in view.
        if (_chosenHere == selected) return;
        _controller.move(point, math.max(camera.zoom, _stationZoom));
      });
    }
  }

  Station? _chosenHere;

  void _afterFrame(VoidCallback move) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _ready) move();
      });

  /// Keeps the origin in the middle, with the nearest stations around it.
  CameraFit _fit() {
    final origin = widget.origin;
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
      padding: const EdgeInsets.all(40),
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
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selected = widget.selected;
    return Semantics(
      label: l10n.stationMapLabel,
      container: true,
      explicitChildNodes: true,
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.card)),
        child: FlutterMap(
          key: const Key('station.map'),
          mapController: _controller,
          options: MapOptions(
            initialCameraFit: _fit(),
            maxZoom: 18,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
            onMapReady: () => _ready = true,
          ),
          children: [
            TileLayer(
              urlTemplate: OsmTiles.url,
              userAgentPackageName: OsmTiles.userAgentPackageName,
              tileProvider: widget.tileProvider,
              tileBuilder: _tile,
              errorTileCallback: _onTileError,
            ),
            if (widget.showYou)
              MarkerLayer(
                markers: [
                  // No key on a Marker: zoomed out to the whole world, the
                  // layer draws it more than once.
                  Marker(
                    point: widget.origin.latLng,
                    width: 48,
                    height: 48,
                    child: Semantics(
                      key: const Key('station.you'),
                      container: true,
                      label: l10n.parkingMarkerYou,
                      child: const YouDot(size: 24, halo: true),
                    ),
                  ),
                ],
              ),
            MarkerClusterLayerWidget(
              options: MarkerClusterLayerOptions(
                markers: _markers,
                size: const Size.square(AppSizes.minTouchTarget),
                maxClusterRadius: 60,
                maxZoom: 18,
                padding: const EdgeInsets.all(48),
                showPolygon: false,
                centerMarkerOnClick: false,
                onMarkerTap: (marker) {
                  final station = (marker as _StationMarker).station;
                  _chosenHere = station;
                  widget.onSelected(station);
                },
                builder: (context, markers) => _Group(count: markers.length),
              ),
            ),
            // Above the groups, so the chosen station is always visible.
            if (selected != null)
              IgnorePointer(
                child: MarkerLayer(
                  markers: [
                    Marker(
                      point: selected.location.latLng,
                      width: 56,
                      height: 56,
                      child: ExcludeSemantics(
                        key: const Key('station.selectedMarker'),
                        child: _Badge(kind: selected.kind, selected: true),
                      ),
                    ),
                  ],
                ),
              ),
            const OsmCredit(textKey: Key('station.mapCredit')),
          ],
        ),
      ),
    );
  }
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
      child: Center(
        child: SizedBox.square(
          dimension: 34,
          child: _Badge(kind: station.kind),
        ),
      ),
    );
  }
}

/// A blue circle for fuel and a navy square for charging. The colours are
/// fixed because the map tiles are light in both themes.
class _Badge extends StatelessWidget {
  const _Badge({required this.kind, this.selected = false});

  final StationKind kind;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final isFuel = kind == StationKind.fuel;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isFuel ? BrandColors.electricBlue : BrandColors.deepBlue,
        shape: isFuel ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isFuel ? null : BorderRadius.circular(8),
        border: Border.all(
          color: selected ? BrandColors.midnightNavy : BrandColors.white,
          width: selected ? 5 : 2,
        ),
        boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black38)],
      ),
      child: Center(
        child: Icon(
          kind.icon,
          size: selected ? 28 : 19,
          color: BrandColors.white,
        ),
      ),
    );
  }
}

/// Several stations close together, with their number.
class _Group extends StatelessWidget {
  const _Group({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: AppLocalizations.of(context).stationCluster(count),
    excludeSemantics: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: BrandColors.white,
        shape: BoxShape.circle,
        border: Border.all(color: BrandColors.electricBlue, width: 3),
        boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black38)],
      ),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$count',
            style: const TextStyle(
              color: BrandColors.midnightNavy,
              fontWeight: AppFontWeights.strong,
              fontSize: 15,
            ),
          ),
        ),
      ),
    ),
  );
}
