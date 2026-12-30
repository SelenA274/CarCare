import 'dart:typed_data';

import 'package:car_care/features/station_finder/application/station_finder_controller.dart';
import 'package:car_care/features/station_finder/domain/station.dart';
import 'package:car_care/features/station_finder/domain/station_directory.dart';
import 'package:car_care/shared/links/link_opener.dart';
import 'package:car_care/shared/location/device_location.dart';
import 'package:car_care/shared/location/geo_point.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_map/flutter_map.dart';

import 'fake_garage_finder.dart';

/// Where [FakeDeviceLocation] is by default.
const GeoPoint testUser = GeoPoint(32.79, 35.53);

Station testStation(
  int id,
  String name, {
  StationKind kind = StationKind.fuel,
  String company = 'חברה א',
  String? address = 'הדוגמה 1',
  GeoPoint at = testUser,
  double north = 0,
  double east = 0,
  int fast = 0,
  int slow = 0,
}) => Station(
  kind: kind,
  id: id,
  name: name,
  company: company,
  address: address,
  location: GeoPoint(at.latitude + north, at.longitude + east),
  fastPoints: fast,
  slowPoints: slow,
);

/// Fictional stations around [testUser]; 0.01 degrees north is about 1.1 km.
final List<Station> testStations = [
  testStation(1, 'תחנה רחוקה', north: 0.03),
  testStation(2, 'תחנה קרובה', north: 0.005),
  testStation(3, 'תחנה אחרת', company: 'חברה ב', north: -0.02),
  testStation(
    1,
    'אתר מהיר',
    kind: StationKind.charging,
    company: 'Operator A',
    east: 0.01,
    fast: 2,
    slow: 4,
  ),
  testStation(
    2,
    'אתר איטי לאורחי המלון',
    kind: StationKind.charging,
    company: 'Operator B',
    address: null,
    east: -0.015,
    slow: 3,
  ),
];

class FakeStationDirectorySource implements StationDirectorySource {
  FakeStationDirectorySource([List<Station>? stations])
    : stations = stations ?? testStations;

  final List<Station> stations;
  bool fails = false;

  @override
  Future<StationDirectory> load() async {
    if (fails) throw const FormatException('broken');
    return StationDirectory(
      fuelDate: DateTime(2025, 12),
      chargingDate: DateTime(2026, 3, 19),
      towns: const [haifa, tiberias],
      stations: stations,
    );
  }
}

StationFinderServices fakeStationFinder({
  StationDirectorySource? directory,
  DeviceLocation? location,
  LinkOpener? links,
}) => StationFinderServices(
  directory: directory ?? FakeStationDirectorySource(),
  location: location ?? FakeDeviceLocation(),
  links: links ?? FakeLinkOpener(),
);

/// Transparent tiles: no network in tests.
class BlankTiles extends TileProvider {
  static final Uint8List _png = Uint8List.fromList(const [
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
    0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
    0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
    0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
    0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
  ]);

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(_png);
}

/// Tiles that never load (offline, or the tile server refused them).
class FailingTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(Uint8List.fromList(const [0, 1, 2, 3]));
}
