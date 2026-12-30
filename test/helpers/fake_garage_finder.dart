import 'dart:async';

import 'package:car_care/features/garage_finder/application/garage_finder_controller.dart';
import 'package:car_care/features/garage_finder/domain/garage_directory.dart';
import 'package:car_care/features/garage_finder/domain/repair_shop.dart';
import 'package:car_care/shared/links/link_opener.dart';
import 'package:car_care/shared/location/device_location.dart';
import 'package:car_care/shared/location/geo_point.dart';
import 'package:car_care/shared/location/town.dart';

const Town tiberias = Town(name: 'טבריה', centre: GeoPoint(32.7922, 35.5312));
const Town haifa = Town(name: 'חיפה', centre: GeoPoint(32.8191, 34.9984));
const Town jatt = Town(name: "ג'ת", centre: GeoPoint(32.3988, 35.0375));

RepairShop testShop(
  int id,
  String name, {
  Town town = tiberias,
  ShopKind kind = ShopKind.garage,
  String? address = 'הדוגמה 1',
  String? phone = '04-0000000',
  Set<RepairGroup> groups = const {RepairGroup.mechanics},
}) => RepairShop(
  id: id,
  name: name,
  kind: kind,
  address: address,
  town: town,
  phone: phone,
  groups: kind == ShopKind.testCentre ? const {} : groups,
);

/// Fictional businesses in three real towns.
final List<RepairShop> testShops = [
  testShop(1, 'מוסך ב', groups: {RepairGroup.tyres}),
  testShop(
    2,
    'מוסך א',
    groups: {RepairGroup.tyres, RepairGroup.airConditioning},
  ),
  testShop(3, 'מוסך ג', groups: {RepairGroup.airConditioning}, phone: null),
  testShop(4, 'מוסך חיפה', town: haifa, address: null),
  testShop(5, 'מכון חיפה', town: haifa, kind: ShopKind.testCentre),
  testShop(6, "מוסך ג'ת", town: jatt),
];

class FakeGarageDirectorySource implements GarageDirectorySource {
  FakeGarageDirectorySource([List<RepairShop>? shops])
    : shops = shops ?? testShops;

  final List<RepairShop> shops;
  bool fails = false;

  @override
  Future<GarageDirectory> load() async {
    if (fails) throw const FormatException('broken');
    return GarageDirectory(date: DateTime(2026, 12, 28), shops: shops);
  }
}

class FakeDeviceLocation implements DeviceLocation {
  FakeDeviceLocation({
    this.accessNow = LocationAccess.granted,
    this.afterRequest = LocationAccess.granted,
    this.here = const GeoPoint(32.79, 35.53),
  });

  LocationAccess accessNow;
  LocationAccess afterRequest;

  /// `null`: the device finds no location.
  GeoPoint? here;
  int requests = 0;
  final List<LocationAccess> openedSettings = [];

  @override
  Future<LocationAccess> access() async => accessNow;

  @override
  Future<LocationAccess> requestAccess() async {
    requests++;
    return accessNow = afterRequest;
  }

  @override
  Future<GeoPoint> current({required Duration timeout}) async {
    final here = this.here;
    if (here != null) return here;
    await Future<void>.delayed(timeout);
    throw const LocationUnavailableException();
  }

  /// Accuracy of [currentPrecise] in metres (Find My Car).
  double? accuracyMeters = 10;
  int preciseReads = 0;

  @override
  Future<LocationFix> currentPrecise({
    Duration timeout = locationReadTimeout,
  }) async {
    preciseReads++;
    final here = this.here;
    if (here != null) {
      return LocationFix(point: here, accuracyMeters: accuracyMeters);
    }
    await Future<void>.delayed(timeout);
    throw const LocationUnavailableException();
  }

  @override
  Future<void> openSettings(LocationAccess access) async =>
      openedSettings.add(access);
}

class FakeLinkOpener implements LinkOpener {
  LinkResult result = LinkResult.opened;
  final List<Uri> web = [];
  final List<String> dialled = [];

  @override
  Future<LinkResult> openWeb(Uri uri) async {
    web.add(uri);
    return result;
  }

  @override
  Future<LinkResult> dial(String phone) async {
    dialled.add(phone);
    return result;
  }
}

GarageFinderServices fakeGarageFinder({
  GarageDirectorySource? directory,
  DeviceLocation? location,
  LinkOpener? links,
}) => GarageFinderServices(
  directory: directory ?? FakeGarageDirectorySource(),
  location: location ?? FakeDeviceLocation(),
  links: links ?? FakeLinkOpener(),
);
