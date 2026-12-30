import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../shared/location/geo_point.dart';
import '../../../shared/location/town.dart';
import '../domain/garage_directory.dart';
import '../domain/repair_shop.dart';

/// Reads assets/data/garages.json, made by tool/build_garages.dart.
/// Nothing is requested from the network (GRF-FR-02).
class AssetGarageDirectorySource implements GarageDirectorySource {
  AssetGarageDirectorySource([AssetBundle? bundle])
    : _bundle = bundle ?? rootBundle;

  static const String path = 'assets/data/garages.json';

  final AssetBundle _bundle;
  GarageDirectory? _loaded;

  @override
  Future<GarageDirectory> load() async => _loaded ??= parseGarageDirectory(
    await _bundle.loadString(path, cache: false),
  );
}

/// Throws a [FormatException] when [json] is not a garage file.
GarageDirectory parseGarageDirectory(String json) {
  try {
    final data = jsonDecode(json) as Map<String, dynamic>;
    final towns = [
      for (final [name as String, lat as num, lon as num]
          in (data['towns'] as List).cast<List<dynamic>>())
        Town(name: name, centre: GeoPoint(lat.toDouble(), lon.toDouble())),
    ];
    String? optional(String value) => value.isEmpty ? null : value;
    return GarageDirectory(
      date: DateTime.parse(data['date'] as String),
      shops: [
        for (final [
              id as int,
              name as String,
              kind as int,
              address as String,
              town as int,
              phone as String,
              groups as int,
            ]
            in (data['garages'] as List).cast<List<dynamic>>())
          RepairShop(
            id: id,
            name: name,
            kind: ShopKind.values[kind],
            address: optional(address),
            town: towns[town],
            phone: optional(phone),
            groups: {
              for (final group in RepairGroup.values)
                if (groups & (1 << group.index) != 0) group,
            },
          ),
      ],
    );
  } on FormatException {
    rethrow;
  } on Object {
    throw const FormatException('Not a garage file');
  }
}
