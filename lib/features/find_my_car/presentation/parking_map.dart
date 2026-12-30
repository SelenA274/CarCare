import 'dart:math' as math;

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
  const ParkingMap({
    super.key,
    required this.car,
    required this.height,
    this.you,
    this.tileProvider,
  });

  final GeoPoint car;
  final double height;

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
          height: widget.height,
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
                      width: 48,
                      height: 48,
                      child: Semantics(
                        container: true,
                        label: l10n.parkingMarkerYou,
                        child: const _YouDot(size: 24, halo: true),
                      ),
                    ),
                  Marker(
                    key: const Key('parking.markerCar'),
                    point: _latLng(widget.car),
                    width: 48,
                    height: 56,
                    alignment: Alignment.topCenter,
                    child: Semantics(
                      container: true,
                      label: l10n.parkingMarkerCar,
                      child: const _CarPin(size: 48),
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

/// The user's marker: a small navy dot in a pale circle, unlike the car's in
/// shape, size and icon, not only in colour. The colours are fixed because
/// the map tiles are light in both themes.
class _YouDot extends StatelessWidget {
  const _YouDot({required this.size, this.halo = false});

  final double size;
  final bool halo;

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: BrandColors.midnightNavy,
        shape: BoxShape.circle,
        border: Border.all(color: BrandColors.white, width: size / 7),
      ),
    );
    if (!halo) return dot;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: BrandColors.midnightNavy.withValues(alpha: 0.2),
        shape: BoxShape.circle,
      ),
      child: Center(child: dot),
    );
  }
}

/// The car's marker: an Electric Blue badge with a car, its tip on the spot.
class _CarPin extends StatelessWidget {
  const _CarPin({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size * 7 / 6,
    child: Stack(
      alignment: Alignment.topCenter,
      children: [
        // The tip: a square on its corner, half behind the badge.
        Positioned(
          bottom: size / 14,
          child: Transform.rotate(
            angle: math.pi / 4,
            child: SizedBox.square(
              dimension: size / 3,
              child: const ColoredBox(color: BrandColors.electricBlue),
            ),
          ),
        ),
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: BrandColors.electricBlue,
            shape: BoxShape.circle,
            border: Border.all(color: BrandColors.white, width: size / 16),
            boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black38)],
          ),
          child: Icon(
            Icons.directions_car,
            size: size * 0.58,
            color: BrandColors.white,
          ),
        ),
      ],
    ),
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
        SizedBox.square(dimension: 24, child: Center(child: mark)),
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
              const _YouDot(size: 16),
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
