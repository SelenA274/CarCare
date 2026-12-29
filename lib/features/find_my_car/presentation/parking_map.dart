import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/location/geo_point.dart';
import '../../../shared/widgets/message_banner.dart';

/// The map of FMC-SCR-01 (FMC-FR-09): OpenStreetMap tiles with their
/// credit always visible (FMC §9.2), the car, and the user when their
/// location is known. Never shows a location that was not read.
class ParkingMap extends StatefulWidget {
  const ParkingMap({super.key, required this.car, this.you, this.tileProvider});

  final GeoPoint car;

  /// The user's location; `null` when it is not known.
  final GeoPoint? you;

  /// Where tiles come from; OpenStreetMap over the network by default
  /// (replaced in tests).
  final TileProvider? tileProvider;

  /// The OpenStreetMap tile usage policy asks every app to identify itself.
  static const String userAgentPackageName = 'com.carcare.car_care';
  static const String tileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  @override
  State<ParkingMap> createState() => _ParkingMapState();
}

class _ParkingMapState extends State<ParkingMap> {
  final MapController _controller = MapController();
  bool _ready = false;

  /// A tile could not be loaded (offline, or the tile server refused it):
  /// the map may be blank, so the user is told what still works.
  bool _tilesFailed = false;

  void _onTileError(TileImage tile, Object error, StackTrace? stackTrace) {
    if (!mounted || _tilesFailed) return;
    // Called while tiles are loading, possibly during a frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_tilesFailed) setState(() => _tilesFailed = true);
    });
  }

  static LatLng _latLng(GeoPoint p) => LatLng(p.latitude, p.longitude);

  CameraFit _fit() => CameraFit.coordinates(
    coordinates: [
      _latLng(widget.car),
      if (widget.you case final you?) _latLng(you),
    ],
    padding: const EdgeInsets.all(56),
    maxZoom: 18,
  );

  @override
  void didUpdateWidget(ParkingMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final moved =
        oldWidget.car.latitude != widget.car.latitude ||
        oldWidget.car.longitude != widget.car.longitude ||
        (oldWidget.you == null) != (widget.you == null);
    // Frames both points once the user's location arrives, or a new spot.
    if (moved && _ready) _controller.fitCamera(_fit());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final you = widget.you;
    final map = Semantics(
      label: l10n.parkingMapLabel,
      container: true,
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.card)),
        child: SizedBox(
          height: 260,
          child: FlutterMap(
            mapController: _controller,
            options: MapOptions(
              initialCameraFit: _fit(),
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onMapReady: () => _ready = true,
            ),
            children: [
              TileLayer(
                urlTemplate: ParkingMap.tileUrl,
                userAgentPackageName: ParkingMap.userAgentPackageName,
                tileProvider: widget.tileProvider,
                errorTileCallback: _onTileError,
              ),
              MarkerLayer(
                markers: [
                  if (you != null)
                    Marker(
                      key: const Key('parking.markerYou'),
                      point: _latLng(you),
                      width: 28,
                      height: 28,
                      child: Semantics(
                        container: true,
                        label: l10n.parkingMarkerYou,
                        child: const _YouDot(border: 3),
                      ),
                    ),
                  Marker(
                    key: const Key('parking.markerCar'),
                    point: _latLng(widget.car),
                    width: 44,
                    height: 44,
                    alignment: Alignment.topCenter,
                    child: Semantics(
                      container: true,
                      label: l10n.parkingMarkerCar,
                      child: const _CarPin(size: 44),
                    ),
                  ),
                ],
              ),
              SimpleAttributionLayer(
                backgroundColor: scheme.surface,
                foregroundColor: scheme.onSurface,
                builder: (_) => Text(
                  l10n.parkingMapCredit,
                  key: const Key('parking.mapCredit'),
                  style: TextStyle(color: scheme.onSurface),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        map,
        const SizedBox(height: AppSpacing.sm),
        _Legend(showYou: you != null),
        if (_tilesFailed) ...[
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            container: true,
            child: MessageBanner.info(
              key: const Key('parking.mapUnavailable'),
              message: l10n.parkingMapUnavailable,
              icon: Icons.map_outlined,
            ),
          ),
        ],
      ],
    );
  }
}

/// The user's marker: a dot with a ring of the surface colour.
class _YouDot extends StatelessWidget {
  const _YouDot({required this.border});

  final double border;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.tertiary,
        shape: BoxShape.circle,
        border: Border.all(color: scheme.surface, width: border),
      ),
    );
  }
}

/// The car's marker: a pin in the primary colour.
class _CarPin extends StatelessWidget {
  const _CarPin({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Icon(
    Icons.location_pin,
    size: size,
    color: Theme.of(context).colorScheme.primary,
    shadows: const [Shadow(blurRadius: 4, color: Colors.black38)],
  );
}

/// Names the markers under the map. Only the markers shown are listed;
/// excluded from semantics because each marker carries its own label.
class _Legend extends StatelessWidget {
  const _Legend({required this.showYou});

  final bool showYou;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    Widget entry(Key key, Widget mark, String label) => Row(
      key: key,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(dimension: 20, child: Center(child: mark)),
        const SizedBox(width: AppSpacing.xs),
        Flexible(child: Text(label, style: style)),
      ],
    );
    return ExcludeSemantics(
      child: Wrap(
        key: const Key('parking.legend'),
        spacing: AppSpacing.lg,
        runSpacing: AppSpacing.xs,
        children: [
          if (showYou)
            entry(
              const Key('parking.legendYou'),
              const SizedBox.square(dimension: 14, child: _YouDot(border: 2)),
              l10n.parkingMarkerYou,
            ),
          entry(
            const Key('parking.legendCar'),
            const _CarPin(size: 20),
            l10n.parkingLegendCar,
          ),
        ],
      ),
    );
  }
}
