import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../shared/location/geo_point.dart';
import '../../../shared/location/town.dart';
import '../domain/station.dart';
import '../domain/station_directory.dart';

/// Reads assets/data/stations.json, made by tool/build_stations.dart.
/// Nothing is requested from the network (FSF-FR-02).
class AssetStationDirectorySource implements StationDirectorySource {
  AssetStationDirectorySource([AssetBundle? bundle])
    : _bundle = bundle ?? rootBundle;

  static const String path = 'assets/data/stations.json';

  final AssetBundle _bundle;
  StationDirectory? _loaded;

  @override
  Future<StationDirectory> load() async => _loaded ??= parseStationDirectory(
    await _bundle.loadString(path, cache: false),
  );
}

/// Throws a [FormatException] when [json] is not a station file.
StationDirectory parseStationDirectory(String json) {
  try {
    final data = jsonDecode(json) as Map<String, dynamic>;
    List<List<dynamic>> rows(String key) =>
        (data[key] as List).cast<List<dynamic>>();
    List<String> names(String key) => (data[key] as List).cast<String>();
    GeoPoint point(num latitude, num longitude) =>
        GeoPoint(latitude.toDouble(), longitude.toDouble());
    String? optional(String value) => value.isEmpty ? null : value;

    final fuelCompanies = names('fuelCompanies');
    final operators = names('chargingCompanies');
    return StationDirectory(
      fuelDate: DateTime.parse(data['fuelDate'] as String),
      chargingDate: DateTime.parse(data['chargingDate'] as String),
      towns: [
        for (final [name as String, lat as num, lon as num] in rows('towns'))
          Town(name: name, centre: point(lat, lon)),
      ]..sort((a, b) => a.name.compareTo(b.name)),
      stations: [
        for (final [
              id as int,
              name as String,
              company as int,
              address as String,
              lat as num,
              lon as num,
            ]
            in rows('fuel'))
          Station(
            kind: StationKind.fuel,
            id: id,
            name: name,
            company: fuelCompanies[company],
            address: optional(address),
            location: point(lat, lon),
          ),
        for (final [
              id as int,
              name as String,
              company as int,
              address as String,
              lat as num,
              lon as num,
              fast as int,
              slow as int,
            ]
            in rows('charging'))
          Station(
            kind: StationKind.charging,
            id: id,
            name: name,
            company: operators[company],
            address: optional(address),
            location: point(lat, lon),
            fastPoints: fast,
            slowPoints: slow,
          ),
      ],
    );
  } on FormatException {
    rethrow;
  } on Object {
    throw const FormatException('Not a station file');
  }
}
