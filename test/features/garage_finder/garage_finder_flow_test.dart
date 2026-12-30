// Garage Finder screens (GRF-SCR-01, GRF-SCR-02), by acceptance criterion.
import 'package:car_care/app/appearance/theme_preference.dart';
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/features/garage_finder/application/garage_finder_controller.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:car_care/shared/links/link_opener.dart';
import 'package:car_care/shared/location/device_location.dart';
import 'package:car_care/shared/location/nearby_controller.dart';
import 'package:car_care/shared/presentation/record_formats.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_garage_finder.dart';
import '../../helpers/fake_vehicle_repository.dart';
import '../../helpers/navigation.dart';
import '../../helpers/pump_app.dart';

Finder _key(String key) => find.byKey(Key(key));
Finder _shop(int id) => _key('finder.shop.$id');

Future<AppLocalizations> _open(
  WidgetTester tester, {
  GarageFinderServices? finder,
  Locale locale = const Locale('he'),
  ThemePreference theme = ThemePreference.light,
  Size size = PhoneSizes.standard,
  double textScale = 1,
}) async {
  final auth = FakeAuthRepository(initialUser: const AuthUser(uid: 'u1'));
  final vehicles = FakeVehicleRepository();
  addTearDown(auth.dispose);
  addTearDown(vehicles.dispose);
  await pumpCarCareApp(
    tester,
    repository: auth,
    garageServices: fakeGarageServices(
      vehicles: vehicles,
      garageFinder: finder,
    ),
    locale: locale,
    theme: theme,
    size: size,
    textScale: textScale,
  );
  await openFromNav(tester, 'services.garageFinder');
  return l10nFor(locale);
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(_key(key));
  await tester.pumpAndSettle();
  await tester.tap(_key(key));
  await tester.pumpAndSettle();
}

Future<void> _chooseTown(WidgetTester tester, String town) async {
  await _tap(tester, 'finder.place');
  await _tap(tester, 'finder.town.$town');
}

void main() {
  testWidgets('GRF-AC-01, GRF-AC-02, GRF-AC-03: without a vehicle, the list '
      'shows the nearest town first, the distance, the source and the date', (
    tester,
  ) async {
    final l10n = await _open(tester);
    expect(_shop(2), findsOneWidget);
    expect(
      tester.getTopLeft(_shop(2)).dy,
      lessThan(tester.getTopLeft(_shop(1)).dy),
    );
    expect(find.text(l10n.finderDistanceUnderOne), findsNWidgets(3));
    expect(
      find.textContaining(l10n.formatDate(DateTime(2026, 12, 28))),
      findsOneWidget,
    );
    expect(find.textContaining('OpenStreetMap'), findsOneWidget);
  });

  testWidgets('GRF-AC-04: a chosen town shows only its garages, without a '
      'distance, and "near me" brings the list back', (tester) async {
    final l10n = await _open(tester);
    await _chooseTown(tester, 'חיפה');
    expect(_shop(4), findsOneWidget);
    expect(_shop(2), findsNothing);
    expect(find.textContaining('ק"מ'), findsNothing);

    await _tap(tester, 'finder.place');
    await _tap(tester, 'finder.nearMe');
    expect(find.text(l10n.finderDistanceUnderOne), findsNWidgets(3));
  });

  testWidgets('the town list can be searched', (tester) async {
    await _open(tester);
    await _tap(tester, 'finder.place');
    await tester.enterText(_key('finder.townSearch'), 'חי');
    await tester.pumpAndSettle();
    expect(_key('finder.town.חיפה'), findsOneWidget);
    expect(_key('finder.town.טבריה'), findsNothing);
    await tester.enterText(_key('finder.townSearch'), 'אבג');
    await tester.pumpAndSettle();
    expect(_key('finder.townNone'), findsOneWidget);
  });

  testWidgets('permission is explained before the system asks', (tester) async {
    final location = FakeDeviceLocation(accessNow: LocationAccess.denied);
    await _open(tester, finder: fakeGarageFinder(location: location));
    expect(_key('finder.explainLocation'), findsOneWidget);
    expect(location.requests, 0);

    await _tap(tester, 'finder.allowLocation');
    expect(location.requests, 1);
    expect(_shop(2), findsOneWidget);
  });

  testWidgets('GRF-AC-05: denied – explanation, settings and the towns; '
      'allowing it in the settings continues', (tester) async {
    final location = FakeDeviceLocation(
      accessNow: LocationAccess.denied,
      afterRequest: LocationAccess.deniedForever,
    );
    final l10n = await _open(
      tester,
      finder: fakeGarageFinder(location: location),
    );
    await _tap(tester, 'finder.allowLocation');
    expect(find.text(l10n.finderLocationDenied), findsOneWidget);
    await _tap(tester, 'finder.openSettings');
    expect(location.openedSettings, [LocationAccess.deniedForever]);

    // Back without a change: still the towns.
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(_key('finder.locationBlocked'), findsOneWidget);

    location.accessNow = LocationAccess.granted;
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(_key('finder.results'), findsOneWidget);
  });

  testWidgets('GRF-AC-05: location is off – a town can still be chosen', (
    tester,
  ) async {
    final location = FakeDeviceLocation(accessNow: LocationAccess.servicesOff);
    final l10n = await _open(
      tester,
      finder: fakeGarageFinder(location: location),
    );
    expect(find.text(l10n.finderLocationOff), findsOneWidget);
    await _tap(tester, 'finder.town.טבריה');
    expect(_shop(2), findsOneWidget);
  });

  testWidgets('GRF-AC-19: no location within 15 seconds – retry or a town', (
    tester,
  ) async {
    final location = FakeDeviceLocation(here: null);
    final finder = GarageFinderController(fakeGarageFinder(location: location));
    addTearDown(finder.dispose);
    finder.start();
    await tester.pump(const Duration(seconds: 14));
    expect(finder.phase, FinderPhase.loading);
    await tester.pump(const Duration(seconds: 1));
    expect(finder.phase, FinderPhase.locationTimedOut);

    await _open(tester, finder: fakeGarageFinder(location: location));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(_key('finder.locationTimeout'), findsOneWidget);
    expect(_key('finder.chooseTown'), findsOneWidget);
    location.here = tiberias.centre;
    await _tap(tester, 'finder.retryLocation');
    expect(_shop(2), findsOneWidget);
  });

  testWidgets('a town chosen while the location is searched is kept', (
    tester,
  ) async {
    final finder = GarageFinderController(
      fakeGarageFinder(location: FakeDeviceLocation(here: null)),
    );
    addTearDown(finder.dispose);
    finder.start();
    await tester.pump(const Duration(seconds: 1));
    finder.showTown(haifa);
    await tester.pump(const Duration(seconds: 20));
    expect(finder.phase, FinderPhase.results);
    expect(finder.town, haifa);
  });

  testWidgets('GRF-AC-06, GRF-AC-07: one or more repair types', (tester) async {
    await _open(tester);
    await _tap(tester, 'finder.group.tyres');
    expect(_shop(1), findsOneWidget);
    expect(_shop(2), findsOneWidget);
    expect(_shop(3), findsNothing);
    await _tap(tester, 'finder.group.airConditioning');
    expect(_shop(1), findsOneWidget);
    expect(_shop(2), findsOneWidget);
    expect(_shop(3), findsOneWidget);
  });

  testWidgets('GRF-AC-08: test centres keep the town and have no filter', (
    tester,
  ) async {
    final l10n = await _open(tester);
    await _chooseTown(tester, 'חיפה');
    await tester.tap(find.text(l10n.finderKindTestCentres));
    await tester.pumpAndSettle();
    expect(_shop(5), findsOneWidget);
    expect(_shop(4), findsNothing);
    expect(_key('finder.filter'), findsNothing);
  });

  testWidgets('GRF-AC-16: nothing matches – the reason and both actions', (
    tester,
  ) async {
    await _open(tester);
    await _chooseTown(tester, 'חיפה');
    await _tap(tester, 'finder.group.tyres');
    expect(_key('finder.empty'), findsOneWidget);
    expect(_key('finder.otherTown'), findsOneWidget);
    await _tap(tester, 'finder.clearFilter');
    expect(_shop(4), findsOneWidget);
  });

  testWidgets('GRF-AC-15: scrolling reaches every result once', (tester) async {
    final shops = [
      for (var i = 0; i < 120; i++)
        testShop(i, 'מוסך ${i.toString().padLeft(3, '0')}'),
    ];
    await _open(
      tester,
      finder: fakeGarageFinder(directory: FakeGarageDirectorySource(shops)),
    );
    expect(_shop(119), findsNothing);
    await tester.scrollUntilVisible(
      _shop(119),
      600,
      scrollable: find.descendant(
        of: _key('finder.results'),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      ),
    );
    expect(_shop(119), findsOneWidget);
  });

  testWidgets('a file that cannot be read shows a message and retry', (
    tester,
  ) async {
    final directory = FakeGarageDirectorySource()..fails = true;
    await _open(tester, finder: fakeGarageFinder(directory: directory));
    expect(_key('finder.loadFailed'), findsOneWidget);
    directory.fails = false;
    await _tap(tester, 'finder.retryLoad');
    expect(_shop(2), findsOneWidget);
  });

  group('details', () {
    testWidgets('GRF-AC-09, GRF-AC-10: everything known, and the dialer', (
      tester,
    ) async {
      final links = FakeLinkOpener();
      final l10n = await _open(tester, finder: fakeGarageFinder(links: links));
      await _tap(tester, 'finder.shop.2');
      expect(find.text(l10n.finderKindGarage), findsOneWidget);
      expect(find.textContaining('הדוגמה 1, טבריה'), findsOneWidget);
      expect(find.textContaining('04-0000000'), findsOneWidget);
      expect(find.text(l10n.finderGroupTyres), findsOneWidget);
      expect(find.text(l10n.finderGroupAirConditioning), findsOneWidget);
      expect(find.text(l10n.finderCallFirst), findsOneWidget);
      await _tap(tester, 'finder.dial');
      expect(links.dialled, ['04-0000000']);
    });

    testWidgets('GRF-AC-11: no phone – a text instead of the button', (
      tester,
    ) async {
      final l10n = await _open(tester);
      await _tap(tester, 'finder.shop.3');
      expect(_key('finder.dial'), findsNothing);
      expect(find.text(l10n.finderNoPhone), findsOneWidget);
    });

    testWidgets('GRF-AC-12, GRF-AC-14: Waze, Google Maps and the search', (
      tester,
    ) async {
      final links = FakeLinkOpener();
      await _open(tester, finder: fakeGarageFinder(links: links));
      await _tap(tester, 'finder.shop.2');
      await _tap(tester, 'finder.navigate');
      await _tap(tester, 'finder.waze');
      await _tap(tester, 'finder.navigate');
      await _tap(tester, 'finder.googleMaps');
      await _tap(tester, 'finder.openMaps');
      expect(
        [for (final uri in links.web) '${uri.host}${uri.path}'],
        [
          'waze.com/ul',
          'www.google.com/maps/dir/',
          'www.google.com/maps/search/',
        ],
      );
    });

    testWidgets('GRF-AC-13, GRF-AC-20: offline and failed openings explain', (
      tester,
    ) async {
      final links = FakeLinkOpener()..result = LinkResult.offline;
      await _open(tester, finder: fakeGarageFinder(links: links));
      await _tap(tester, 'finder.shop.2');
      await _tap(tester, 'finder.openMaps');
      expect(_key('finder.offline'), findsOneWidget);
      links.result = LinkResult.failed;
      await _tap(tester, 'finder.navigate');
      await _tap(tester, 'finder.waze');
      expect(_key('finder.openFailed'), findsOneWidget);
    });
  });

  group('NFR-07, NFR-17: no overflow, and accessible', () {
    for (final locale in const [Locale('he'), Locale('en')]) {
      for (final theme in const [ThemePreference.light, ThemePreference.dark]) {
        for (final (size, scale) in const [
          (PhoneSizes.standard, 1.0),
          (PhoneSizes.small, 2.0),
        ]) {
          testWidgets('${locale.languageCode} ${theme.name} x$scale', (
            tester,
          ) async {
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

            final location = FakeDeviceLocation(
              accessNow: LocationAccess.denied,
              afterRequest: LocationAccess.deniedForever,
            );
            await _open(
              tester,
              finder: fakeGarageFinder(location: location),
              locale: locale,
              theme: theme,
              size: size,
              textScale: scale,
            );
            await check();
            await _tap(tester, 'finder.allowLocation');
            await check();
            await tester.scrollUntilVisible(
              _key('finder.town.טבריה'),
              200,
              scrollable: find.byType(Scrollable).first,
            );
            await _tap(tester, 'finder.town.טבריה');
            await _tap(tester, 'finder.group.tyres');
            await check();
            await tester.scrollUntilVisible(
              _shop(2),
              200,
              scrollable: find.byType(Scrollable).first,
            );
            await _tap(tester, 'finder.shop.2');
            await check();
            await _tap(tester, 'finder.navigate');
            await check();
            semantics.dispose();
          });
        }
      }
    }
  });
}
