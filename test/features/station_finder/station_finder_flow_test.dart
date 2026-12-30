// Fuel Station Finder screen (FSF-SCR-01), by acceptance criterion.
import 'package:car_care/app/theme.dart';
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/features/station_finder/application/station_finder_controller.dart';
import 'package:car_care/features/station_finder/domain/station.dart';
import 'package:car_care/features/station_finder/presentation/station_finder_screen.dart';
import 'package:car_care/features/station_finder/presentation/station_kind_selector.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:car_care/shared/links/link_opener.dart';
import 'package:car_care/shared/location/device_location.dart';
import 'package:car_care/shared/location/geo_point.dart';
import 'package:car_care/shared/location/nearby_controller.dart';
import 'package:car_care/shared/presentation/record_formats.dart';
import 'package:car_care/shared/widgets/map_parts.dart';
import 'package:car_care/shared/widgets/record_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_garage_finder.dart';
import '../../helpers/fake_station_finder.dart';
import '../../helpers/fake_vehicle_repository.dart';
import '../../helpers/navigation.dart';
import '../../helpers/pump_app.dart';

Finder _key(String key) => find.byKey(Key(key));
Finder _fuel(int id) => _key('station.item.fuel.$id');
Finder _charging(int id) => _key('station.item.charging.$id');

Future<AppLocalizations> _open(
  WidgetTester tester, {
  StationFinderServices? services,
  VehicleType? vehicle,
  TileProvider? tiles,
  Locale locale = const Locale('he'),
  bool dark = false,
  Size size = const Size(400, 1400),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: dark ? AppTheme.dark(locale) : AppTheme.light(locale),
      home: StationFinderScreen(
        services: services ?? fakeStationFinder(),
        vehicle: vehicle,
        tileProvider: tiles ?? BlankTiles(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return l10nFor(locale);
}

/// Raises the list: closed, half open, open.
Future<void> _raise(WidgetTester tester, {int steps = 1}) async {
  for (var i = 0; i < steps; i++) {
    await tester.tap(_key('station.sheetButton'));
    await tester.pumpAndSettle();
  }
}

double _sheetTop(WidgetTester tester) =>
    tester.getTopLeft(_key('station.sheetHeader')).dy;

/// Where [station] is drawn on the screen.
Offset _onScreen(WidgetTester tester, Station station) =>
    tester.getTopLeft(_key('station.map')) +
    _camera(tester).latLngToScreenOffset(station.location.latLng);

/// In the part of the map that neither the filters nor the list cover.
void _expectVisibleOnMap(WidgetTester tester, Station station) {
  final point = _onScreen(tester, station);
  expect(point.dy, lessThan(_sheetTop(tester)));
  expect(
    point.dy,
    greaterThan(tester.getBottomLeft(_key('station.filters')).dy),
  );
}

Set<StationKind> _shownKinds(WidgetTester tester) =>
    tester.widget<StationKindSelector>(find.byType(StationKindSelector)).kinds;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Scrolls the list itself: a drag may move the sheet instead.
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  final list = tester
      .widget<CustomScrollView>(_key('station.results'))
      .controller!;
  while (finder.evaluate().isEmpty) {
    expect(list.offset, lessThan(list.position.maxScrollExtent));
    list.jumpTo(list.offset + 200);
    await tester.pumpAndSettle();
  }
}

MapCamera _camera(WidgetTester tester) =>
    MapCamera.of(tester.element(find.byType(TileLayer)));

void main() {
  testWidgets('FSF-AC-01: from Services, without a vehicle, both kinds', (
    tester,
  ) async {
    final auth = FakeAuthRepository(initialUser: const AuthUser(uid: 'u1'));
    final vehicles = FakeVehicleRepository();
    addTearDown(auth.dispose);
    addTearDown(vehicles.dispose);
    await pumpCarCareApp(
      tester,
      repository: auth,
      garageServices: fakeGarageServices(
        vehicles: vehicles,
        stationFinder: fakeStationFinder(
          location: FakeDeviceLocation(accessNow: LocationAccess.denied),
        ),
      ),
    );
    await openFromNav(tester, 'services.stationFinder');
    expect(_shownKinds(tester), {StationKind.fuel, StationKind.charging});
  });

  testWidgets('FSF-AC-02: the sources and both dates are at the end', (
    tester,
  ) async {
    final l10n = await _open(tester);
    await _raise(tester, steps: 2);
    await tester.drag(_fuel(2), const Offset(0, -3000));
    await tester.pumpAndSettle();
    final source = find.textContaining(l10n.formatDate(DateTime(2025, 12)));
    expect(source, findsWidgets);
    final text = tester.widget<Text>(source.last).data!;
    expect(text, contains(l10n.formatDate(DateTime(2026, 3, 19))));
    expect(text, contains('data.gov.il'));
    expect(text, contains('OpenStreetMap'));
  });

  testWidgets('FSF-AC-02: the same sources open from the map', (tester) async {
    final l10n = await _open(tester);
    await _tap(tester, _key('station.sources'));
    final text = tester
        .widget<Text>(
          find.descendant(
            of: _key('station.sourcesSheet'),
            matching: find.textContaining('data.gov.il'),
          ),
        )
        .data!;
    expect(text, contains(l10n.formatDate(DateTime(2025, 12))));
    expect(text, contains(l10n.formatDate(DateTime(2026, 3, 19))));
    expect(text, contains('OpenStreetMap'));
  });

  testWidgets('FSF-AC-03: an electric vehicle shows charging only', (
    tester,
  ) async {
    await _open(tester, vehicle: VehicleType.electric);
    await _raise(tester);
    expect(_charging(1), findsOneWidget);
    expect(_fuel(2), findsNothing);
  });

  testWidgets('FSF-AC-04: a plug-in hybrid shows both, with other icons', (
    tester,
  ) async {
    await _open(tester, vehicle: VehicleType.plugInHybrid);
    await _raise(tester);
    Finder icon(Finder card, IconData icon) =>
        find.descendant(of: card, matching: find.byIcon(icon));
    expect(icon(_fuel(2), Icons.local_gas_station), findsOneWidget);
    expect(icon(_charging(1), Icons.ev_station), findsOneWidget);
  });

  testWidgets('FSF-AC-05: the last kind stays chosen', (tester) async {
    final l10n = await _open(tester, vehicle: VehicleType.petrol);
    await _raise(tester);
    await _tap(tester, find.text(l10n.stationKindFuel));
    expect(_fuel(2), findsOneWidget);
    expect(_charging(1), findsNothing);
    await _tap(tester, find.text(l10n.stationKindCharging));
    expect(_charging(1), findsOneWidget);
  });

  testWidgets('FSF-AC-06: map and list show the same, the nearest first', (
    tester,
  ) async {
    final l10n = await _open(tester, vehicle: VehicleType.petrol);
    expect(find.text(l10n.stationCountFuel(3)), findsOneWidget);
    await _raise(tester, steps: 2);
    final tops = [
      for (final id in [2, 3, 1]) tester.getTopLeft(_fuel(id)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.text(l10n.stationMetres(ltr('556'))), findsOneWidget);
    expect(find.text(l10n.stationKm(ltr('2.2'))), findsOneWidget);
    expect(_key('station.marker.fuel.2'), findsOneWidget);
    expect(_key('station.marker.charging.1'), findsNothing);
    expect(_key('station.you'), findsOneWidget);
    expect(_key('station.mapCredit'), findsOneWidget);
  });

  testWidgets('FSF-AC-07: a marker marks its station in the list', (
    tester,
  ) async {
    await _open(tester, vehicle: VehicleType.petrol);
    expect(_key('station.navigate'), findsNothing);
    await tester.tap(_key('station.marker.fuel.3'));
    await tester.pumpAndSettle();
    final card = find.ancestor(of: _fuel(3), matching: find.byType(Card));
    for (final action in ['station.navigate', 'station.openMaps']) {
      expect(find.descendant(of: card, matching: _key(action)), findsOneWidget);
    }
    // In view without scrolling, on the map and in the list.
    expect(_key('station.navigate').hitTestable(), findsOneWidget);
    _expectVisibleOnMap(tester, testStations[2]);
    // First in the list, and there once.
    expect(
      tester.getTopLeft(_fuel(3)).dy,
      lessThan(tester.getTopLeft(_fuel(2)).dy),
    );
  });

  testWidgets('FSF-AC-07: a far station chosen on the map is in view', (
    tester,
  ) async {
    await _open(
      tester,
      vehicle: VehicleType.petrol,
      size: PhoneSizes.standard,
      services: fakeStationFinder(
        directory: FakeStationDirectorySource([
          for (var i = 0; i < 200; i++)
            testStation(i, 'תחנה $i', north: 0.0001 * i, east: 0.0001 * i),
          testStation(900, 'רחוקה', north: -0.03, east: 0.03),
        ]),
      ),
    );
    tester
        .widget<FlutterMap>(find.byType(FlutterMap))
        .mapController!
        .move(testStation(0, '', north: -0.03, east: 0.03).location.latLng, 15);
    await tester.pumpAndSettle();
    await tester.tap(_key('station.marker.fuel.900'));
    await tester.pumpAndSettle();
    expect(_fuel(900).hitTestable(), findsOneWidget);
    expect(_key('station.navigate').hitTestable(), findsOneWidget);
  });

  testWidgets('FSF-AC-08: operator, both numbers and the availability note', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final l10n = await _open(tester, vehicle: VehicleType.electric);
    await _raise(tester);
    expect(find.text(l10n.stationAvailability), findsNothing);
    await _tap(tester, _charging(1));
    expect(
      find.textContaining(l10n.stationOperator(isolated('Operator A'))),
      findsOneWidget,
    );
    expect(find.text('${l10n.stationFastPoints} 2'), findsOneWidget);
    expect(find.text('${l10n.stationSlowPoints} 4'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(RegExp.escape(l10n.stationPoints(2, 4)))),
      findsOneWidget,
    );
    expect(find.text(l10n.stationAvailability), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('FSF-AC-09: one company, and all of them again', (tester) async {
    final l10n = await _open(tester, vehicle: VehicleType.petrol);
    await _raise(tester);
    await _tap(tester, _key('station.companies'));
    expect(_key('station.company.Operator A'), findsNothing);
    await _tap(tester, _key('station.company.חברה ב'));
    await _tap(tester, _key('station.companyApply'));
    expect(_fuel(3), findsOneWidget);
    expect(_fuel(2), findsNothing);
    expect(
      find.text(l10n.stationCompanyOne(isolated('חברה ב'))),
      findsOneWidget,
    );
    await _tap(tester, _key('station.companies'));
    await _tap(tester, _key('station.companyClear'));
    await _tap(tester, _key('station.companyApply'));
    expect(_fuel(2), findsOneWidget);
  });

  testWidgets('FSF PRD §6.4: a company of the other kind leaves the filter', (
    tester,
  ) async {
    final finder = StationFinderController(fakeStationFinder());
    addTearDown(finder.dispose);
    await finder.start();
    finder
      ..showCompanies({'חברה ב', 'Operator A'})
      ..showKinds({StationKind.charging});
    expect(finder.companies, {'Operator A'});
    finder.showKinds({});
    expect(finder.kinds, {StationKind.charging});
  });

  testWidgets('FSF-AC-10: fast charging only keeps the fuel stations', (
    tester,
  ) async {
    await _open(tester);
    await _raise(tester, steps: 2);
    await _tap(tester, _key('station.fastOnly'));
    expect(_charging(2), findsNothing);
    expect(_charging(1), findsOneWidget);
    expect(_fuel(2), findsOneWidget);
  });

  testWidgets('FSF-AC-11, FSF-AC-13: Waze, Google Maps and the search', (
    tester,
  ) async {
    final links = FakeLinkOpener();
    await _open(tester, services: fakeStationFinder(links: links));
    await _raise(tester);
    await _tap(tester, _fuel(2));
    await _tap(tester, _key('station.navigate'));
    await _tap(tester, _key('finder.waze'));
    await _tap(tester, _key('station.navigate'));
    await _tap(tester, _key('finder.googleMaps'));
    await _tap(tester, _key('station.openMaps'));
    final station = testStations[1];
    final position =
        '${station.location.latitude},${station.location.longitude}';
    expect(links.web[0].host, 'waze.com');
    expect(links.web[0].queryParameters['ll'], position);
    expect(links.web[1].queryParameters['destination'], position);
    expect(links.web[2].path, '/maps/search/');
    expect(links.web[2].queryParameters['query'], contains(station.name));
  });

  testWidgets('FSF-AC-12, FSF-AC-20: offline and failed openings explain', (
    tester,
  ) async {
    final links = FakeLinkOpener()..result = LinkResult.offline;
    await _open(tester, services: fakeStationFinder(links: links));
    await _raise(tester);
    await _tap(tester, _fuel(2));
    await _tap(tester, _key('station.openMaps'));
    expect(_key('finder.offline'), findsOneWidget);
    links.result = LinkResult.failed;
    await _tap(tester, _key('station.navigate'));
    await _tap(tester, _key('finder.waze'));
    expect(_key('finder.openFailed'), findsOneWidget);
  });

  testWidgets('FSF-AC-14: denied – explained, then a town and distances from '
      'its centre', (tester) async {
    final location = FakeDeviceLocation(
      accessNow: LocationAccess.denied,
      afterRequest: LocationAccess.deniedForever,
    );
    final l10n = await _open(
      tester,
      services: fakeStationFinder(location: location),
    );
    expect(find.text(l10n.stationLocationWhy), findsOneWidget);
    expect(location.requests, 0);
    await _tap(tester, _key('finder.allowLocation'));
    expect(find.text(l10n.stationLocationDenied), findsOneWidget);
    await _tap(tester, _key('finder.openSettings'));
    expect(location.openedSettings, [LocationAccess.deniedForever]);
    await _tap(tester, _key('finder.town.טבריה'));
    expect(_fuel(2), findsOneWidget);
    expect(find.textContaining(isolated('טבריה')), findsWidgets);
    expect(_key('station.you'), findsNothing);
    expect(location.preciseReads, 0);
  });

  testWidgets('FSF-AC-15: nothing matches – message and "clear filter"', (
    tester,
  ) async {
    await _open(tester, vehicle: VehicleType.electric);
    await _tap(tester, _key('station.companies'));
    await _tap(tester, _key('station.company.Operator B'));
    await _tap(tester, _key('station.companyApply'));
    await _tap(tester, _key('station.fastOnly'));
    expect(_key('station.empty'), findsOneWidget);
    await _tap(tester, _key('station.clearFilter'));
    expect(_charging(1), findsOneWidget);
    expect(_charging(2), findsOneWidget);
  });

  testWidgets('FSF-AC-16: without internet a message replaces the map; the '
      'list and the filters work', (tester) async {
    await _open(tester, tiles: FailingTiles());
    expect(_key('station.mapOffline'), findsOneWidget);
    expect(_key('station.map'), findsNothing);
    expect(_fuel(2), findsOneWidget);
    await _tap(tester, _key('station.fastOnly'));
    expect(_charging(2), findsNothing);
    await _tap(tester, _fuel(2));
    expect(_key('station.navigate'), findsOneWidget);
    // Retry tries the map again.
    tester
        .widget<CustomScrollView>(_key('station.results'))
        .controller!
        .jumpTo(0);
    await tester.pumpAndSettle();
    await tester.tap(_key('station.retryMap'));
    await tester.pump();
    expect(_key('station.map'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('FSF-AC-19: no location within 15 seconds – retry or a town', (
    tester,
  ) async {
    final location = FakeDeviceLocation(here: null);
    final finder = StationFinderController(
      fakeStationFinder(location: location),
    );
    addTearDown(finder.dispose);
    finder.start();
    await tester.pump(const Duration(seconds: 14));
    expect(finder.phase, FinderPhase.loading);
    await tester.pump(const Duration(seconds: 1));
    expect(finder.phase, FinderPhase.locationTimedOut);

    await _open(tester, services: fakeStationFinder(location: location));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(_key('finder.locationTimeout'), findsOneWidget);
    expect(_key('finder.chooseTown'), findsOneWidget);
    location.here = testUser;
    await _tap(tester, _key('finder.retryLocation'));
    expect(_fuel(2), findsOneWidget);
  });

  testWidgets('FSF-AC-21: close stations are one marker with a number, and '
      'separate when zoomed in', (tester) async {
    await _open(
      tester,
      vehicle: VehicleType.petrol,
      services: fakeStationFinder(
        directory: FakeStationDirectorySource([
          for (var i = 0; i < 3; i++)
            testStation(i, 'תחנה $i', north: i / 2000),
          testStation(9, 'רחוקה', north: 0.05),
        ]),
      ),
    );
    final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    map.mapController!.move(_camera(tester).center, 11);
    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);
    expect(_key('station.marker.fuel.1'), findsNothing);
    map.mapController!.move(
      testStation(1, '', north: 1 / 2000).location.latLng,
      18,
    );
    await tester.pumpAndSettle();
    expect(find.text('3'), findsNothing);
    expect(_key('station.marker.fuel.1'), findsOneWidget);
  });

  testWidgets('FSF-AC-22: a station chosen in the list is centred on the map', (
    tester,
  ) async {
    await _open(tester, vehicle: VehicleType.petrol);
    await _raise(tester, steps: 2);
    await _tap(tester, _fuel(1));
    // In the middle of what the filters and the list leave of the map.
    final point = _onScreen(tester, testStations.first);
    final top = tester.getBottomLeft(_key('station.filters')).dy;
    expect(point.dx, closeTo(200, 1));
    expect(point.dy, closeTo((top + _sheetTop(tester)) / 2, 6));
    expect(_key('station.selectedMarker'), findsOneWidget);
    expect(_key('station.navigate'), findsOneWidget);
    // It keeps its place in the list.
    expect(
      tester.getTopLeft(_fuel(1)).dy,
      greaterThan(tester.getTopLeft(_fuel(3)).dy),
    );
  });

  testWidgets('a map that shows the whole world keeps working with a chosen '
      'station', (tester) async {
    await _open(
      tester,
      vehicle: VehicleType.petrol,
      services: fakeStationFinder(
        location: FakeDeviceLocation(here: const GeoPoint(37.42, -122.08)),
      ),
    );
    await _raise(tester);
    await _tap(tester, _fuel(2));
    tester
        .widget<FlutterMap>(find.byType(FlutterMap))
        .mapController!
        .move(const GeoPoint(20, 0).latLng, 0);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_key('station.selectedMarker'), findsWidgets);
  });

  testWidgets('FSF-AC-23: a town instead of "near me", and back', (
    tester,
  ) async {
    final l10n = await _open(tester, vehicle: VehicleType.petrol);
    await _raise(tester);
    await _tap(tester, _key('finder.place'));
    await _tap(tester, _key('finder.town.חיפה'));
    _expectVisibleOnMap(tester, testStation(0, '', at: haifa.centre));
    expect(find.textContaining(isolated('חיפה')), findsWidgets);
    expect(find.text(l10n.stationMetres(ltr('556'))), findsNothing);
    await _tap(tester, _key('finder.place'));
    await _tap(tester, _key('finder.nearMe'));
    expect(find.text(l10n.stationMetres(ltr('556'))), findsOneWidget);
  });

  testWidgets('the recenter button shows the user again, without reading the '
      'location', (tester) async {
    final location = FakeDeviceLocation();
    await _open(
      tester,
      vehicle: VehicleType.petrol,
      services: fakeStationFinder(location: location),
    );
    final before = _camera(tester);
    tester
        .widget<FlutterMap>(find.byType(FlutterMap))
        .mapController!
        .move(haifa.centre.latLng, 8);
    await tester.pumpAndSettle();
    await _tap(tester, _key('station.recenter'));
    expect(
      _camera(tester).center.latitude,
      closeTo(before.center.latitude, 1e-4),
    );
    expect(_camera(tester).zoom, closeTo(before.zoom, 1e-3));
    expect(location.preciseReads, 1);
  });

  testWidgets('the sheet has three positions, by button and by dragging; the '
      'filters stay free', (tester) async {
    await _open(tester, size: PhoneSizes.standard);
    final closed = _sheetTop(tester);
    await _raise(tester);
    final half = _sheetTop(tester);
    await _raise(tester);
    final open = _sheetTop(tester);
    expect(closed, greaterThan(half));
    expect(half, greaterThan(open));
    expect(_key('station.recenter'), findsNothing);
    expect(_key('station.companies').hitTestable(), findsOneWidget);
    await _raise(tester);
    expect(_sheetTop(tester), closed);
    // The map has most of the screen.
    expect(closed / tester.view.physicalSize.height * 3, greaterThan(0.8));

    await tester.drag(_key('station.sheetHeader'), const Offset(0, -260));
    await tester.pumpAndSettle();
    expect(_sheetTop(tester), closeTo(half, 1));
    await tester.fling(_key('station.sheetHeader'), const Offset(0, 120), 1500);
    await tester.pumpAndSettle();
    expect(_sheetTop(tester), closeTo(closed, 1));
  });

  testWidgets("the sheet's header has room for the town's whole name", (
    tester,
  ) async {
    final l10n = await _open(tester, vehicle: VehicleType.petrol);
    await _tap(tester, _key('finder.place'));
    await _tap(tester, _key('finder.town.חיפה'));
    final nearest = find.textContaining(l10n.stationNearest('').trim());
    final text = tester.renderObject<RenderParagraph>(
      find.descendant(of: nearest, matching: find.byType(RichText)),
    );
    expect(text.didExceedMaxLines, isFalse);
    expect(
      tester.getBottomLeft(nearest).dy,
      lessThanOrEqualTo(tester.getBottomLeft(_key('station.sheetHeader')).dy),
    );
  });

  testWidgets('groups are small, and smaller on a map of a wide area', (
    tester,
  ) async {
    await _open(
      tester,
      vehicle: VehicleType.petrol,
      services: fakeStationFinder(
        directory: FakeStationDirectorySource([
          for (var i = 0; i < 60; i++) testStation(i, 'תחנה $i'),
        ]),
      ),
    );
    Size group() => tester.getSize(
      find.ancestor(
        of: find.text('60'),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    map.mapController!.move(testUser.latLng, 12);
    await tester.pumpAndSettle();
    expect(group(), const Size.square(36));
    map.mapController!.move(testUser.latLng, 8);
    await tester.pumpAndSettle();
    expect(group(), const Size.square(32));
  });

  testWidgets('with reduced motion the map and the sheet move at once', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _open(tester, vehicle: VehicleType.petrol);
    final closed = _sheetTop(tester);
    await tester.tap(_key('station.sheetButton'));
    await tester.pump();
    expect(_sheetTop(tester), lessThan(closed));
    await tester.tap(_fuel(2));
    await tester.pump();
    await tester.pump();
    _expectVisibleOnMap(tester, testStations[1]);
  });

  testWidgets('a file that cannot be read shows a message and retry', (
    tester,
  ) async {
    final directory = FakeStationDirectorySource()..fails = true;
    await _open(tester, services: fakeStationFinder(directory: directory));
    expect(_key('finder.loadFailed'), findsOneWidget);
    directory.fails = false;
    await _tap(tester, _key('finder.retryLoad'));
    expect(_fuel(2), findsOneWidget);
  });

  group('NFR-07, NFR-17: no overflow, and accessible', () {
    for (final locale in const [Locale('he'), Locale('en')]) {
      for (final dark in const [false, true]) {
        for (final (size, scale) in const [
          (PhoneSizes.standard, 1.0),
          (PhoneSizes.small, 2.0),
        ]) {
          testWidgets('${locale.languageCode} ${dark ? 'dark' : 'light'} '
              'x$scale', (tester) async {
            final semantics = tester.ensureSemantics();
            Future<void> check() async {
              expect(tester.takeException(), isNull);
              await expectLater(
                tester,
                meetsGuideline(androidTapTargetGuideline),
              );
              await expectLater(
                tester,
                meetsGuideline(labeledTapTargetGuideline),
              );
              await expectLater(tester, meetsGuideline(textContrastGuideline));
            }

            for (final tiles in [BlankTiles(), FailingTiles()]) {
              await tester.pumpWidget(const SizedBox());
              await _open(
                tester,
                // Without the far one: the map's edge would cut its marker,
                // and a cut marker is smaller than it is.
                services: fakeStationFinder(
                  directory: FakeStationDirectorySource(
                    testStations.skip(1).toList(),
                  ),
                ),
                tiles: tiles,
                locale: locale,
                dark: dark,
                size: size,
                textScale: scale,
              );
              await check();
              if (tiles is BlankTiles) await _raise(tester);
              await check();
              await _raise(tester);
              await check();
              await _scrollTo(tester, _charging(1));
              await _tap(tester, _charging(1));
              await check();
            }
            await _tap(tester, _key('station.companies'));
            await _tap(tester, _key('station.company.Operator B'));
            await check();
            semantics.dispose();
          });
        }
      }
    }
  });
}
