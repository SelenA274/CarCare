// The bundled copy of the dataset and the search rules (GRF PRD §9).
import 'dart:convert';
import 'dart:io';

import 'package:car_care/features/garage_finder/data/asset_garage_directory_source.dart';
import 'package:car_care/features/garage_finder/domain/garage_directory.dart';
import 'package:car_care/features/garage_finder/domain/repair_shop.dart';
import 'package:car_care/features/garage_finder/domain/shop_links.dart';
import 'package:car_care/shared/location/geo_point.dart';
import 'package:car_care/shared/location/town.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_garage_finder.dart';

void main() {
  group('bundled file', () {
    final text = File(AssetGarageDirectorySource.path).readAsStringSync();
    final directory = parseGarageDirectory(text);

    test('has the garages and test centres of the dataset, each once', () {
      final garages = directory.shops.where((s) => s.kind == ShopKind.garage);
      expect(garages.length, greaterThan(4500));
      expect(directory.shops.length - garages.length, greaterThan(50));
      expect(
        directory.shops.map((s) => s.id).toSet(),
        hasLength(directory.shops.length),
      );
    });

    test('every garage has a repair group and every group has garages', () {
      for (final shop in directory.shops) {
        expect(shop.groups.isEmpty, shop.kind == ShopKind.testCentre);
        expect(shop.name, isNotEmpty);
      }
      for (final group in RepairGroup.values) {
        expect(directory.shops.any((s) => s.groups.contains(group)), isTrue);
      }
    });

    test('every town has one centre, inside the area of the dataset', () {
      expect(
        directory.towns.map((t) => t.name).toSet(),
        hasLength(directory.towns.length),
      );
      for (final town in directory.towns) {
        expect(town.centre.latitude, inInclusiveRange(29.4, 33.4));
        expect(town.centre.longitude, inInclusiveRange(34.2, 35.95));
      }
    });

    test('towns that share a name with another place are the right ones', () {
      GeoPoint centre(String name) =>
          directory.towns.singleWhere((t) => t.name == name).centre;
      const near = 5000;
      // Not the towns of the same name near Jenin, in Samaria and in Syria.
      expect(
        centre('עראבה').distanceTo(const GeoPoint(32.849, 35.336)),
        lessThan(near),
      );
      expect(
        centre("ג'ת").distanceTo(const GeoPoint(32.399, 35.038)),
        lessThan(near),
      );
      expect(
        centre("בית ג'ן").distanceTo(const GeoPoint(32.964, 35.378)),
        lessThan(near),
      );
    });

    test('phones have at least six digits', () {
      for (final shop in directory.shops) {
        final phone = shop.phone;
        if (phone == null) continue;
        expect(
          phone.replaceAll(RegExp(r'\D'), '').length,
          greaterThanOrEqualTo(6),
        );
      }
    });

    test('GRF-AC-18: holds only the listed fields, without the manager', () {
      final data = jsonDecode(text) as Map<String, dynamic>;
      expect(data.keys, ['date', 'towns', 'garages']);
      for (final row in data['garages'] as List) {
        // id, name, kind, address, town, phone, groups
        expect(row, hasLength(7));
      }
      expect(text, isNot(contains('menahel')));
    });
  });

  test('a broken file is reported as a FormatException', () {
    for (final json in ['', '[]', '{}', '{"date":"2026-12-28","towns":[]}']) {
      expect(() => parseGarageDirectory(json), throwsFormatException);
    }
  });

  group('search', () {
    final directory = GarageDirectory(
      date: DateTime(2026, 12, 28),
      shops: testShops,
    );
    List<int> ids(List<ShopResult> results) => [
      for (final r in results) r.shop.id,
    ];

    test('GRF-FR-03: nearest town first, by name inside a town', () {
      final results = directory.near(tiberias.centre, kind: ShopKind.garage);
      expect(ids(results), [2, 1, 3, 4, 6]);
      expect(results.first.metres, 0);
      expect(results[3].metres, closeTo(49900, 500));
    });

    test('GRF-FR-04: only the chosen town, without a distance', () {
      final results = directory.inTown(tiberias, kind: ShopKind.garage);
      expect(ids(results), [2, 1, 3]);
      expect(results.every((r) => r.metres == null), isTrue);
    });

    test('GRF-AC-07: at least one of the chosen groups, each once', () {
      expect(
        ids(
          directory.inTown(
            tiberias,
            kind: ShopKind.garage,
            groups: {RepairGroup.tyres, RepairGroup.airConditioning},
          ),
        ),
        [2, 1, 3],
      );
      expect(
        ids(
          directory.inTown(
            tiberias,
            kind: ShopKind.garage,
            groups: {RepairGroup.tyres},
          ),
        ),
        [2, 1],
      );
    });

    test('GRF-FR-07: the repair filter does not hide test centres', () {
      expect(
        ids(
          directory.inTown(
            haifa,
            kind: ShopKind.testCentre,
            groups: {RepairGroup.tyres},
          ),
        ),
        [5],
      );
    });

    test('town search ignores spaces, hyphens and quotation marks', () {
      expect(directory.towns.matching(' גת '), [jatt]);
      expect(directory.towns.matching('ג׳ת'), [jatt]);
      expect(directory.towns.matching('ירוחם'), isEmpty);
      expect(directory.towns.matching(''), hasLength(3));
    });
  });

  test('GRF-AC-12, GRF-AC-14: links hold the address and town', () {
    final shop = testShop(1, 'מוסך א');
    expect(shop.wazeUri.host, 'waze.com');
    expect(shop.wazeUri.queryParameters, {
      'q': 'הדוגמה 1, טבריה',
      'navigate': 'yes',
    });
    expect(shop.googleMapsRouteUri.path, '/maps/dir/');
    expect(
      shop.googleMapsRouteUri.queryParameters['destination'],
      'הדוגמה 1, טבריה',
    );
    expect(
      shop.googleMapsSearchUri.queryParameters['query'],
      'מוסך א, הדוגמה 1, טבריה',
    );
    expect(
      testShop(2, 'ב', address: null).wazeUri.queryParameters['q'],
      'טבריה',
    );
  });

  test('links leave out the PO box; the shown address keeps it', () {
    const cases = {
      'הבדיל 7 ת ד 361': 'הבדיל 7, טבריה',
      'נמל אילת ת.ד.37': 'נמל אילת, טבריה',
      "רח' הסדן 6 תד' 2719": "רח' הסדן 6, טבריה",
      'האצל 12, ת.ד. 5063, א.ת. חדש': 'האצל 12, א.ת. חדש, טבריה',
      'ת.ד.1725 רח הירדן': 'רח הירדן, טבריה',
      'ת.דלק דור ת ד 7753': 'ת.דלק דור, טבריה',
      'שדרות ספיר ת.דלק פז': 'שדרות ספיר ת.דלק פז, טבריה',
      'ת.ד. 7199': 'טבריה',
    };
    cases.forEach((address, expected) {
      final shop = testShop(1, 'מוסך א', address: address);
      expect(shop.mapAddress, expected);
      expect(shop.wazeUri.queryParameters['q'], expected);
      expect(shop.googleMapsRouteUri.queryParameters['destination'], expected);
      expect(
        shop.googleMapsSearchUri.queryParameters['query'],
        'מוסך א, $expected',
      );
      expect(shop.fullAddress, '$address, טבריה');
    });
  });

  test('no address of the bundled file loses anything but a PO box', () {
    final shops = parseGarageDirectory(
      File(AssetGarageDirectorySource.path).readAsStringSync(),
    ).shops;
    String letters(String text) => text.replaceAll(RegExp('[^א-תa-zA-Z]'), '');
    var changed = 0;
    for (final shop in shops) {
      final before = letters(shop.fullAddress);
      final after = letters(shop.mapAddress);
      if (before == after) continue;
      changed++;
      // Two letters for each PO box; one address has two of them.
      expect(before.length - after.length, anyOf(2, 4), reason: before);
    }
    expect(changed, greaterThan(1500));
  });
}
