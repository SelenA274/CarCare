// The bundled copy of the datasets and the search rules (FSF PRD §5, §9).
import 'dart:io';

import 'package:car_care/features/station_finder/application/station_finder_controller.dart';
import 'package:car_care/features/station_finder/data/asset_station_directory_source.dart';
import 'package:car_care/features/station_finder/domain/station.dart';
import 'package:car_care/features/station_finder/domain/station_directory.dart';
import 'package:car_care/features/station_finder/domain/station_links.dart';
import 'package:car_care/features/station_finder/presentation/station_texts.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/shared/location/geo_point.dart';
import 'package:car_care/shared/location/town.dart';
import 'package:car_care/shared/widgets/record_widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_garage_finder.dart';
import '../../helpers/fake_station_finder.dart';
import '../../helpers/pump_app.dart';

const _fuel = {StationKind.fuel};
const _charging = {StationKind.charging};
const _both = {StationKind.fuel, StationKind.charging};

void main() {
  group('bundled file', () {
    final directory = parseStationDirectory(
      File(AssetStationDirectorySource.path).readAsStringSync(),
    );
    Iterable<Station> of(StationKind kind) =>
        directory.stations.where((s) => s.kind == kind);

    test('has the stations and sites of the datasets, each once', () {
      for (final (kind, atLeast) in [
        (StationKind.fuel, 1200),
        (StationKind.charging, 2000),
      ]) {
        expect(of(kind).length, greaterThan(atLeast));
        expect(of(kind).map((s) => s.id).toSet(), hasLength(of(kind).length));
      }
      expect(of(StationKind.charging).any((s) => s.fastPoints > 0), isTrue);
    });

    test('every station has a name, a company and a position', () {
      for (final s in directory.stations) {
        expect(s.name, isNotEmpty);
        expect(s.company, isNotEmpty);
        expect(s.location.latitude, inInclusiveRange(29.4, 33.4));
        expect(s.location.longitude, inInclusiveRange(34.2, 35.95));
        if (s.kind == StationKind.charging) {
          expect(s.fastPoints + s.slowPoints, greaterThan(0));
        }
      }
    });

    test('FSF-AC-18: no site for authorised users only', () {
      expect(directory.stations.where((s) => s.name.contains('מורשים')), []);
    });

    test('FSF-AC-09: spellings of one company are merged', () {
      final companies = directory.companies(_both);
      expect(companies, containsAll(['דור אלון', 'Lishatech', 'ZenEv']));
      for (final other in ['דור-אלון', 'LishatechCPW', 'ZenEvCEP']) {
        expect(companies, isNot(contains(other)));
      }
    });

    test('positions include the datum shift: the known place of a station', () {
      // "סונול אח"י", Eilat: OpenStreetMap and the dataset's own corrected
      // position agree. Without the shift it would be about 77 m away.
      final station = of(StationKind.fuel)
          .singleWhere((s) => s.name == 'סונול אח"י');
      expect(
        station.location.distanceTo(const GeoPoint(29.570703, 34.961461)),
        lessThan(10),
      );
    });

    test('a broken file is reported as a FormatException', () {
      for (final text in ['', '[]', '{"fuelDate":"2025-12-01"}']) {
        expect(() => parseStationDirectory(text), throwsFormatException);
      }
    });
  });

  group('search', () {
    late StationDirectory directory;
    setUp(() async => directory = await FakeStationDirectorySource().load());
    List<String> names(List<StationResult> results) => [
      for (final r in results) r.station.name,
    ];

    test('FSF-FR-05: the nearest first', () {
      expect(names(directory.near(testUser, kinds: _fuel)), [
        'תחנה קרובה',
        'תחנה אחרת',
        'תחנה רחוקה',
      ]);
      expect(
        directory.near(testUser, kinds: _fuel).first.metres,
        closeTo(556, 1),
      );
    });

    test('FSF-FR-08: one or more companies, of the kinds shown', () {
      expect(directory.companies(_fuel), ['חברה א', 'חברה ב']);
      expect(directory.companies(_charging), ['Operator A', 'Operator B']);
      expect(
        names(directory.near(testUser, kinds: _both, companies: {'חברה ב'})),
        ['תחנה אחרת'],
      );
      expect(
        directory.near(
          testUser,
          kinds: _both,
          companies: {'חברה ב', 'Operator A'},
        ),
        hasLength(2),
      );
    });

    test('FSF-AC-10: fast only hides slow sites and no fuel station', () {
      final results = directory.near(testUser, kinds: _both, fastOnly: true);
      expect(results, hasLength(4));
      expect(names(results), isNot(contains('אתר איטי לאורחי המלון')));
    });
  });

  test('FSF-FR-03: the kinds for each type of vehicle', () {
    expect(stationKindsFor(VehicleType.petrol), _fuel);
    expect(stationKindsFor(VehicleType.diesel), _fuel);
    expect(stationKindsFor(VehicleType.hybrid), _fuel);
    expect(stationKindsFor(VehicleType.electric), _charging);
    expect(stationKindsFor(VehicleType.plugInHybrid), _both);
    expect(stationKindsFor(null), _both);
  });

  group('links', () {
    test('FSF-FR-10: navigation goes to the position of the station', () {
      final station = testStation(1, 'תחנה');
      expect(station.wazeUri.queryParameters, {
        'll': '32.79,35.53',
        'navigate': 'yes',
      });
      expect(
        station.googleMapsRouteUri.queryParameters['destination'],
        '32.79,35.53',
      );
    });

    test('FSF-FR-11: the search has the name, company and address', () {
      String? query(Station s) =>
          s.googleMapsSearchUri.queryParameters['query'];
      expect(query(testStation(1, 'תחנה')), 'תחנה, חברה א, הדוגמה 1');
      expect(query(testStation(1, 'תחנה', address: null)), 'תחנה, חברה א');
    });
  });

  test('FSF PRD §8.4: metres up to 1,000 and kilometres above', () async {
    final l10n = await l10nFor(const Locale('en'));
    expect(l10n.stationDistance(349.6, null), l10n.stationMetres(ltr('350')));
    expect(l10n.stationDistance(1000, null), l10n.stationMetres(ltr('1,000')));
    expect(l10n.stationDistance(1001, null), l10n.stationKm(ltr('1.0')));
    expect(l10n.stationDistance(12340, null), l10n.stationKm(ltr('12.3')));
    expect(
      l10n.stationDistance(12340, haifa),
      l10n.stationKmFromTown(ltr('12.3'), isolated('חיפה')),
    );
  });

  test('towns can be found without their punctuation', () {
    expect(const [haifa, jatt].matching('ג׳ת'), [jatt]);
  });
}
