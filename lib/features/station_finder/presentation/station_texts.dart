import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/location/town.dart';
import '../../../shared/presentation/record_formats.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../domain/station.dart';
import '../domain/station_directory.dart';

/// Fuel and charging differ in icon and text, never in colour alone
/// (FSF PRD §8.5).
extension StationKindIcon on StationKind {
  IconData get icon => switch (this) {
    StationKind.fuel => Icons.local_gas_station,
    StationKind.charging => Icons.ev_station,
  };
}

/// Texts of the Fuel Station Finder. Names, companies and addresses from
/// the datasets stay as they are in both languages (FSF PRD §8.4).
extension StationTexts on AppLocalizations {
  String stationKind(StationKind kind) => switch (kind) {
    StationKind.fuel => stationFuel,
    StationKind.charging => stationCharging,
  };

  String stationCompany(Station station) => switch (station.kind) {
    StationKind.fuel => isolated(station.company),
    StationKind.charging => stationOperator(isolated(station.company)),
  };

  static String _number(double metres, String localeName) {
    final whole = metres.round();
    return ltr(
      whole <= 1000
          ? NumberFormat.decimalPattern(localeName).format(whole)
          : NumberFormat('#,##0.0', localeName).format(metres / 1000),
    );
  }

  /// Metres up to 1,000 and kilometres above (FSF PRD §8.4); with [town],
  /// marked as measured from its centre (FSF-FR-12).
  String stationDistance(double metres, Town? town) {
    final inMetres = metres.round() <= 1000;
    final distance = _number(metres, localeName);
    if (town == null) {
      return inMetres ? stationMetres(distance) : stationKm(distance);
    }
    final name = isolated(town.name);
    return inMetres
        ? stationMetresFromTown(distance, name)
        : stationKmFromTown(distance, name);
  }

  /// The number and unit that [stationDistance] starts with.
  String stationDistanceShort(double metres) {
    final distance = _number(metres, localeName);
    return metres.round() <= 1000
        ? stationMetresShort(distance)
        : stationKmShort(distance);
  }

  String stationCount(int count, Set<StationKind> kinds) => switch ((
    kinds.contains(StationKind.fuel),
    kinds.contains(StationKind.charging),
  )) {
    (true, false) => stationCountFuel(count),
    (false, true) => stationCountCharging(count),
    _ => stationCountBoth(count),
  };

  String stationSources(StationDirectory directory) => stationSource(
    formatDate(directory.fuelDate),
    formatDate(directory.chargingDate),
  );
}
