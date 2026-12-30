import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../app/theme_tokens.dart';
import '../../l10n/app_localizations.dart';
import '../location/geo_point.dart';

/// OpenStreetMap's tiles, for every map in the app.
abstract final class OsmTiles {
  static const String url = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  /// The tile usage policy asks every app to identify itself.
  static const String userAgentPackageName = 'com.carcare.car_care';
}

extension GeoPointOnMap on GeoPoint {
  LatLng get latLng => LatLng(latitude, longitude);
}

/// The credit OpenStreetMap requires, always visible on the map.
class OsmCredit extends StatelessWidget {
  const OsmCredit({super.key, required this.textKey});

  final Key textKey;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SimpleAttributionLayer(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      builder: (_) => Text(
        AppLocalizations.of(context).parkingMapCredit,
        key: textKey,
        style: TextStyle(color: scheme.onSurface),
      ),
    );
  }
}

/// The user's marker: a small navy dot in a pale circle, unlike every other
/// marker in shape and size, not only in colour. The colours are fixed
/// because the map tiles are light in both themes.
class YouDot extends StatelessWidget {
  const YouDot({super.key, required this.size, this.halo = false});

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
