import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../domain/station.dart';

/// The two colours of the Fuel Station Finder: CarCare's blue for fuel and
/// teal for charging. Green is not used, because it means "success" in the
/// app. The kinds also differ in icon and shape (FSF PRD §8.5).
extension StationColors on StationKind {
  static const Color _teal = Color(0xFF0F766E);

  /// Fill of a marker, below white. The same in both themes.
  Color get marker => switch (this) {
    StationKind.fuel => BrandColors.electricBlue,
    StationKind.charging => _teal,
  };

  /// Text and icons on the page, and on [container].
  Color accent(ColorScheme scheme) => switch (this) {
    StationKind.fuel => scheme.primary,
    StationKind.charging =>
      scheme.brightness == Brightness.dark ? const Color(0xFF6FD6C9) : _teal,
  };

  /// A quiet background of what is chosen.
  Color container(ColorScheme scheme) => switch (this) {
    StationKind.fuel => scheme.primaryContainer,
    StationKind.charging =>
      scheme.brightness == Brightness.dark
          ? const Color(0xFF10352F)
          : const Color(0xFFDDF1EE),
  };
}

/// What floats on the map: a soft shadow in light, a hairline in dark.
const double stationFloatingElevation = 2;
const Color stationShadow = Color(0x590D1B2A);

/// A height or width made for unscaled text, for the user's text size.
/// Android enlarges small text more than large, so [size] is not scaled as
/// if it were a font size.
double scaledText(BuildContext context, double size) =>
    size * MediaQuery.textScalerOf(context).scale(14) / 14;
