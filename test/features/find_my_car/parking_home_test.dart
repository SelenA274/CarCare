// Find My Car on Home (SCR-02): the "Parked here" button and the "Car
// parked" card. Traceability: FMC-FR-01, FR-02, FR-04, FR-05, FR-08,
// FR-11, FMC-AC-01 to 08, 13, 14, 18, FMC §6.4, §8.3 to §8.5.
import 'dart:async';

import 'package:car_care/app/theme.dart';
import 'package:car_care/features/dashboard/presentation/dashboard_screen.dart';
import 'package:car_care/features/find_my_car/application/parking_controller.dart';
import 'package:car_care/features/find_my_car/application/parking_notifications.dart';
import 'package:car_care/features/find_my_car/domain/parking_notification.dart';
import 'package:car_care/features/find_my_car/domain/parking_spot.dart';
import 'package:car_care/features/find_my_car/presentation/parking_details_screen.dart';
import 'package:car_care/features/vehicles/application/garage_controller.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/links/link_opener.dart';
import 'package:car_care/shared/location/device_location.dart';
import 'package:car_care/shared/location/geo_point.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_garage_finder.dart';
import '../../helpers/fake_notifier.dart';
import '../../helpers/fake_parking.dart';
import '../../helpers/fake_vehicle_repository.dart';
import '../../helpers/pump_app.dart';

const GeoPoint here = GeoPoint(32.0853, 34.7818);
const Locale hebrew = Locale('he');
const Locale english = Locale('en');

Finder _key(String key) => find.byKey(Key(key));

void main() {
  late FakeParkingRepository repo;
  late FakeDeviceLocation location;
  late ParkingController parking;
  late FakeLinkOpener links;
  late FakeReminderNotifier notifier;
  late List<bool> opened;

  setUp(() {
    repo = FakeParkingRepository();
    location = FakeDeviceLocation(here: here);
    links = FakeLinkOpener();
    notifier = FakeReminderNotifier();
    opened = [];
  });

  tearDown(() => repo.dispose());

  /// A spot on the "server".
  ParkingSpot seed({
    String? note = 'Level -2, B14',
    DateTime? endTime,
    bool withLocation = true,
  }) => repo.server['u1'] = ParkingSpot(
    savedAt: repo.nextSavedAt(),
    location: withLocation ? here : null,
    accuracyMeters: withLocation ? 8 : null,
    note: note,
    endTime: endTime,
  );

  /// Home with [vehicles]; the parking loads unless [loaded] is false.
  Future<AppLocalizations> pumpHome(
    WidgetTester tester, {
    List<Vehicle>? vehicles,
    Locale locale = hebrew,
    ThemeMode mode = ThemeMode.light,
    bool withParking = true,
    bool loaded = true,
    bool withOpen = true,
    Size size = PhoneSizes.standard,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    if (textScale != 1) {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    final vehicleRepo = FakeVehicleRepository(
      initial: vehicles ?? [testVehicle()],
    );
    final garage = GarageController(repository: vehicleRepo, ownerId: 'u1')
      ..start();
    parking = ParkingController(
      ownerId: 'u1',
      repository: repo,
      location: location,
      notifications: ParkingNotifications(
        notifier: notifier,
        markers: FakeParkingReminderMarkers(),
      )..updateTexts(FakeParkingNotificationTexts()),
      locationTimeout: const Duration(milliseconds: 50),
    )..start();
    addTearDown(() {
      parking.dispose();
      garage.dispose();
      vehicleRepo.dispose();
    });
    if (loaded) repo.emit('u1');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(locale),
        darkTheme: AppTheme.dark(locale),
        themeMode: mode,
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: DashboardScreen(
          garage: garage,
          services: fakeGarageServices(
            vehicles: vehicleRepo,
            garageFinder: fakeGarageFinder(links: links),
          ),
          onAddVehicle: () {},
          onOpenGarage: () {},
          parking: withParking ? parking : null,
          onOpenParking: withOpen
              ? ({required bool justSaved}) => opened.add(justSaved)
              : null,
        ),
      ),
    );
    if (loaded) {
      await tester.pumpAndSettle();
    } else {
      // The button's progress indicator never settles.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }
    return l10nFor(locale);
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(_key(key));
    await tester.pumpAndSettle();
    await tester.tap(_key(key));
    await tester.pumpAndSettle();
  }

  bool enabled(WidgetTester tester, String key) =>
      tester
          .widget<ButtonStyleButton>(
            find.descendant(
              of: _key(key),
              matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
            ),
          )
          .onPressed !=
      null;

  group('the entry point (FMC-FR-01)', () {
    testWidgets('FMC-AC-01: an active vehicle and no spot show "Parked '
        'here" below the refuel action', (tester) async {
      final l10n = await pumpHome(tester);
      expect(_key('parking.parkedHere'), findsOneWidget);
      expect(find.text(l10n.parkingParkedHere), findsOneWidget);
      expect(
        tester.getTopLeft(_key('parking.parkedHere')).dy,
        greaterThan(tester.getTopLeft(_key('dashboard.addFuel')).dy),
      );
      expect(enabled(tester, 'parking.parkedHere'), isTrue);
    });

    testWidgets('below both actions of a plug-in hybrid', (tester) async {
      await pumpHome(
        tester,
        vehicles: [
          testVehicle(
            vehicleType: VehicleType.plugInHybrid,
            powertrain: Powertrain.electricPetrol,
          ),
        ],
      );
      expect(
        tester.getTopLeft(_key('parking.parkedHere')).dy,
        greaterThan(tester.getTopLeft(_key('dashboard.addCharging')).dy),
      );
    });

    testWidgets('FMC-AC-02: no active vehicle, no spot: no button', (
      tester,
    ) async {
      await pumpHome(tester, vehicles: []);
      expect(_key('dashboard.emptyState'), findsOneWidget);
      expect(_key('parking.parkedHere'), findsNothing);
      expect(_key('parking.card'), findsNothing);
    });

    testWidgets('only an archived vehicle: no button', (tester) async {
      await pumpHome(
        tester,
        vehicles: [testVehicle(status: VehicleStatus.archived)],
      );
      expect(_key('parking.parkedHere'), findsNothing);
    });

    testWidgets('Home without Find My Car is unchanged', (tester) async {
      await pumpHome(tester, withParking: false);
      expect(_key('dashboard.addFuel'), findsOneWidget);
      expect(_key('parking.parkedHere'), findsNothing);
    });

    testWidgets('while the spot loads, the button waits', (tester) async {
      final l10n = await pumpHome(tester, loaded: false);
      expect(enabled(tester, 'parking.parkedHere'), isFalse);
      expect(find.bySemanticsLabel(l10n.parkingLoading), findsOneWidget);
      repo.emit('u1');
      await tester.pumpAndSettle();
      expect(enabled(tester, 'parking.parkedHere'), isTrue);
    });
  });

  group('saving (FMC-FR-02)', () {
    testWidgets('FMC-AC-03: saved once the server confirmed; the card '
        'replaces the button and SCR-01 is asked to open', (tester) async {
      final l10n = await pumpHome(tester);
      await tap(tester, 'parking.parkedHere');
      expect(repo.saveCalls, 1);
      expect(repo.server['u1']!.location, here);
      // SCR-01 confirms the new spot (FMC §8.3), not Home.
      expect(find.text(l10n.parkingSaved), findsNothing);
      expect(opened, [true]);
      expect(_key('parking.parkedHere'), findsNothing);
      expect(_key('parking.card'), findsOneWidget);
      expect(find.text(l10n.parkingCardTitle), findsOneWidget);
    });

    testWidgets('the card appears only from the server\'s data', (
      tester,
    ) async {
      repo.autoEmit = false;
      await pumpHome(tester);
      await tap(tester, 'parking.parkedHere');
      expect(repo.saveCalls, 1);
      expect(_key('parking.card'), findsNothing);
      repo.emit('u1');
      await tester.pumpAndSettle();
      expect(_key('parking.card'), findsOneWidget);
    });

    testWidgets('FMC-AC-04: a double tap saves once', (tester) async {
      await pumpHome(tester);
      await tester.tap(_key('parking.parkedHere'));
      await tester.tap(_key('parking.parkedHere'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(repo.saveCalls, 1);
    });

    testWidgets('busy while saving: disabled with a progress label', (
      tester,
    ) async {
      final l10n = await pumpHome(tester);
      repo.hold = Completer<void>();
      await tester.tap(_key('parking.parkedHere'));
      await tester.pump();
      await tester.pump();
      expect(enabled(tester, 'parking.parkedHere'), isFalse);
      expect(find.bySemanticsLabel(l10n.parkingSaving), findsOneWidget);
      repo.hold!.complete();
      await tester.pumpAndSettle();
      expect(_key('parking.card'), findsOneWidget);
    });

    testWidgets('FMC-AC-18: offline: nothing saved, message and retry', (
      tester,
    ) async {
      final l10n = await pumpHome(tester);
      repo.failNext = DataFailure.network;
      await tap(tester, 'parking.parkedHere');
      expect(_key('parking.homeSaveError'), findsOneWidget);
      expect(
        find.text(l10n.parkingSaveFailed(l10n.dataErrorNetwork)),
        findsOneWidget,
      );
      expect(_key('parking.card'), findsNothing);
      expect(opened, isEmpty);
      await tap(tester, 'parking.retrySave');
      expect(repo.saveCalls, 2);
      expect(_key('parking.card'), findsOneWidget);
      expect(_key('parking.homeSaveError'), findsNothing);
    });

    testWidgets('a save that reached the server late is confirmed', (
      tester,
    ) async {
      final l10n = await pumpHome(tester);
      repo
        ..failNext = DataFailure.network
        ..applyDespiteFailure = true;
      await tap(tester, 'parking.parkedHere');
      expect(_key('parking.homeSaveError'), findsOneWidget);
      repo.emit('u1');
      await tester.pumpAndSettle();
      expect(find.text(l10n.parkingSavedLate), findsOneWidget);
      expect(_key('parking.card'), findsOneWidget);
      expect(repo.saveCalls, 1);
    });
  });

  group('without a location (FMC-FR-04)', () {
    testWidgets('first use: the explanation, then the system asks', (
      tester,
    ) async {
      location.accessNow = LocationAccess.denied;
      final l10n = await pumpHome(tester);
      await tap(tester, 'parking.parkedHere');
      expect(_key('parking.sheet'), findsOneWidget);
      expect(find.text(l10n.parkingLocationWhy), findsOneWidget);
      expect(repo.saveCalls, 0);
      await tap(tester, 'parking.allowLocation');
      expect(location.requests, 1);
      expect(repo.saveCalls, 1);
      expect(_key('parking.sheet'), findsNothing);
      expect(_key('parking.card'), findsOneWidget);
      expect(opened, [true]);
    });

    testWidgets('FMC-AC-06: declined: explanation, settings and a required '
        'note', (tester) async {
      location
        ..accessNow = LocationAccess.denied
        ..afterRequest = LocationAccess.denied;
      final l10n = await pumpHome(tester);
      await tap(tester, 'parking.parkedHere');
      await tap(tester, 'parking.allowLocation');
      expect(find.text(l10n.parkingLocationDenied), findsOneWidget);
      await tap(tester, 'parking.openSettings');
      expect(location.openedSettings, [LocationAccess.denied]);
      await tap(tester, 'parking.saveNoteOnly');
      expect(find.text(l10n.parkingNoteRequired), findsOneWidget);
      expect(repo.saveCalls, 0);
      await tester.enterText(_key('parking.note'), '  Level -2, B14 ');
      await tap(tester, 'parking.saveNoteOnly');
      expect(repo.saveCalls, 1);
      expect(repo.server['u1']!.hasLocation, isFalse);
      expect(repo.server['u1']!.note, 'Level -2, B14');
      expect(_key('parking.sheet'), findsNothing);
      expect(find.text('Level -2, B14'), findsOneWidget);
    });

    testWidgets('location off on the device', (tester) async {
      location.accessNow = LocationAccess.servicesOff;
      final l10n = await pumpHome(tester);
      await tap(tester, 'parking.parkedHere');
      expect(find.text(l10n.parkingLocationOff), findsOneWidget);
      await tap(tester, 'parking.openSettings');
      expect(location.openedSettings, [LocationAccess.servicesOff]);
    });

    testWidgets('FMC-AC-07: no location within the limit: retry or a note', (
      tester,
    ) async {
      location.here = null;
      final l10n = await pumpHome(tester);
      await tester.tap(_key('parking.parkedHere'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.text(l10n.parkingLocationTimeout), findsOneWidget);
      expect(_key('parking.note'), findsOneWidget);
      location.here = here;
      await tap(tester, 'parking.retryLocation');
      expect(repo.saveCalls, 1);
      expect(_key('parking.card'), findsOneWidget);
    });

    testWidgets('FMC-AC-08: no more than 100 characters can be entered', (
      tester,
    ) async {
      location.accessNow = LocationAccess.deniedForever;
      final l10n = await pumpHome(tester);
      await tap(tester, 'parking.parkedHere');
      await tester.enterText(_key('parking.note'), 'א' * 101);
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(_key('parking.note'));
      expect(field.controller!.text, 'א' * 100);
      expect(find.textContaining('100/100'), findsOneWidget);
      expect(find.text(l10n.parkingNoteTooLong), findsNothing);
      await tap(tester, 'parking.saveNoteOnly');
      expect(repo.saveCalls, 1);
      expect(repo.server['u1']!.note, 'א' * 100);
    });

    testWidgets('without SCR-01, Home confirms the saved spot', (tester) async {
      final l10n = await pumpHome(tester, withOpen: false);
      await tap(tester, 'parking.parkedHere');
      expect(repo.saveCalls, 1);
      expect(find.text(l10n.parkingSaved), findsOneWidget);
    });

    testWidgets('FMC-AC-18: offline: the note stays on the screen', (
      tester,
    ) async {
      location.accessNow = LocationAccess.deniedForever;
      final l10n = await pumpHome(tester);
      await tap(tester, 'parking.parkedHere');
      await tester.enterText(_key('parking.note'), 'B14');
      repo.failNext = DataFailure.network;
      await tap(tester, 'parking.saveNoteOnly');
      expect(_key('parking.saveError'), findsOneWidget);
      expect(
        find.text(l10n.parkingSaveFailed(l10n.dataErrorNetwork)),
        findsOneWidget,
      );
      expect(find.text('B14'), findsOneWidget, reason: 'kept');
      expect(repo.server['u1'], isNull);
      // Closed and opened again: the note is still there.
      Navigator.of(tester.element(_key('parking.sheet'))).pop();
      await tester.pumpAndSettle();
      await tap(tester, 'parking.parkedHere');
      expect(
        tester.widget<TextField>(_key('parking.note')).controller!.text,
        'B14',
      );
      await tap(tester, 'parking.saveNoteOnly');
      expect(repo.server['u1']!.note, 'B14');
    });
  });

  group('the "Car parked" card (FMC-FR-08)', () {
    testWidgets('FMC-AC-13: the note and the time left replace the button', (
      tester,
    ) async {
      final end = DateTime.now().add(const Duration(minutes: 90));
      seed(endTime: end);
      final l10n = await pumpHome(tester, locale: english);
      expect(_key('parking.parkedHere'), findsNothing);
      expect(find.text('Level -2, B14'), findsOneWidget);
      final time = tester.widget<Text>(
        find.descendant(
          of: _key('parking.cardTimeLeft'),
          matching: find.textContaining('left'),
        ),
      );
      expect(
        time.textSpan!.toPlainText(),
        matches(RegExp(r'1:(30:00|29:5\d)')),
      );
      expect(time.semanticsLabel, l10n.parkingTimeLeft('1 h 30 min'));
      expect(find.textContaining('Until'), findsOneWidget);
    });

    testWidgets('minutes only under an hour, in Hebrew', (tester) async {
      seed(endTime: DateTime.now().add(const Duration(minutes: 25)));
      final l10n = await pumpHome(tester);
      final time = tester.widget<Text>(
        find.byWidgetPredicate(
          (w) =>
              w is Text &&
              w.semanticsLabel ==
                  l10n.parkingTimeLeft(l10n.parkingDurationMinutes(25)),
        ),
      );
      expect(time.textSpan!.toPlainText(), matches(RegExp(r'2(5:00|4:5\d)')));
    });

    testWidgets('no end time: no time line', (tester) async {
      seed();
      await pumpHome(tester);
      expect(_key('parking.cardTimeLeft'), findsNothing);
      expect(_key('parking.cardEnded'), findsNothing);
    });

    testWidgets('FMC-AC-14: an ended parking says so, as text', (tester) async {
      seed(endTime: DateTime.now().subtract(const Duration(minutes: 5)));
      final l10n = await pumpHome(tester);
      expect(find.text(l10n.parkingTimeEnded), findsOneWidget);
      expect(_key('parking.cardTimeLeft'), findsNothing);
      expect(_key('parking.parkedHere'), findsNothing);
    });

    testWidgets('tapping the card asks to open SCR-01', (tester) async {
      seed();
      await pumpHome(tester);
      await tap(tester, 'parking.card');
      expect(opened, [false]);
    });

    testWidgets('FMC §6.4: the card stays after the only vehicle was '
        'archived', (tester) async {
      seed(withLocation: false, note: 'B14');
      await pumpHome(
        tester,
        vehicles: [testVehicle(status: VehicleStatus.archived)],
      );
      expect(_key('parking.card'), findsOneWidget);
      expect(_key('dashboard.emptyState'), findsOneWidget);
      expect(
        tester.getTopLeft(_key('parking.card')).dy,
        lessThan(tester.getTopLeft(_key('dashboard.emptyState')).dy),
      );
    });

    testWidgets('… and after it was deleted', (tester) async {
      seed();
      await pumpHome(tester, vehicles: []);
      expect(_key('parking.card'), findsOneWidget);
    });

    testWidgets('found on another device: the button returns', (tester) async {
      seed();
      await pumpHome(tester);
      repo.server['u1'] = null;
      repo.emit('u1');
      await tester.pumpAndSettle();
      expect(_key('parking.card'), findsNothing);
      expect(_key('parking.parkedHere'), findsOneWidget);
    });
  });

  group('the actions of the card', () {
    testWidgets('"Navigate" opens walking directions, not SCR-01', (
      tester,
    ) async {
      seed();
      await pumpHome(tester);
      await tap(tester, 'parking.cardNavigate');
      expect(links.web, [ParkingDetailsScreen.walkingRoute(here)]);
      expect(opened, isEmpty);
      expect(_key('parking.cardError'), findsNothing);
    });

    testWidgets('directions that do not open: a message', (tester) async {
      seed();
      final l10n = await pumpHome(tester);
      links.result = LinkResult.offline;
      await tap(tester, 'parking.cardNavigate');
      expect(find.text(l10n.parkingNavigateOffline), findsOneWidget);
      links.result = LinkResult.opened;
      await tap(tester, 'parking.cardNavigate');
      expect(_key('parking.cardError'), findsNothing);
    });

    testWidgets('a note-only spot has nowhere to navigate to', (tester) async {
      seed(withLocation: false);
      await pumpHome(tester);
      expect(_key('parking.cardNavigate'), findsNothing);
      expect(_key('parking.cardFound'), findsOneWidget);
    });

    testWidgets('"Found" removes the spot and its reminder; the button '
        'returns', (tester) async {
      seed();
      await pumpHome(tester);
      await tap(tester, 'parking.cardFound');
      await tap(tester, 'parking.foundConfirm');
      expect(repo.deleteCalls, 1);
      expect(repo.server['u1'], isNull);
      expect(notifier.cancelled, contains(ParkingNotification.id));
      expect(_key('parking.card'), findsNothing);
      expect(_key('parking.parkedHere'), findsOneWidget);
      expect(opened, isEmpty);
    });

    testWidgets('"Found" asks first; cancelling or closing the question '
        'keeps the spot', (tester) async {
      final spot = seed();
      final l10n = await pumpHome(tester);
      await tap(tester, 'parking.cardFound');
      expect(find.text(l10n.parkingFoundTitle), findsOneWidget);
      expect(find.text(l10n.parkingFoundBody), findsOneWidget);
      await tap(tester, 'parking.foundCancel');
      await tap(tester, 'parking.cardFound');
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(repo.deleteCalls, 0);
      expect(repo.server['u1'], spot);
      expect(_key('parking.card'), findsOneWidget);
      expect(opened, isEmpty);
    });

    testWidgets('a spot saved elsewhere while "Found" asks is kept', (
      tester,
    ) async {
      seed();
      await pumpHome(tester);
      await tap(tester, 'parking.cardFound');
      seed(note: 'New spot');
      repo.emit('u1');
      await tester.pumpAndSettle();
      await tap(tester, 'parking.foundConfirm');
      expect(repo.deleteCalls, 0);
      expect(find.text('New spot'), findsOneWidget);
    });

    testWidgets('"Found" offline: the card stays, with a message that a new '
        'spot does not keep', (tester) async {
      seed();
      final l10n = await pumpHome(tester);
      repo.failNext = DataFailure.network;
      await tap(tester, 'parking.cardFound');
      await tap(tester, 'parking.foundConfirm');
      expect(
        find.text(l10n.parkingFoundFailed(l10n.dataErrorNetwork)),
        findsOneWidget,
      );
      expect(repo.server['u1'], isNotNull);
      expect(_key('parking.card'), findsOneWidget);
      seed(note: 'Elsewhere');
      repo.emit('u1');
      await tester.pumpAndSettle();
      expect(_key('parking.cardError'), findsNothing);
    });

    testWidgets('a double tap on "Found" removes once; both wait', (
      tester,
    ) async {
      seed();
      await pumpHome(tester);
      repo.hold = Completer<void>();
      await tester.tap(_key('parking.cardFound'));
      await tester.tap(_key('parking.cardFound'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget, reason: 'asked once');
      await tap(tester, 'parking.foundConfirm');
      expect(enabled(tester, 'parking.cardFound'), isFalse);
      expect(enabled(tester, 'parking.cardNavigate'), isFalse);
      repo.hold!.complete();
      await tester.pumpAndSettle();
      expect(repo.deleteCalls, 1);
    });
  });

  group('offline viewing (FMC-FR-11)', () {
    testWidgets('the spot is not shown without the server; retry', (
      tester,
    ) async {
      seed();
      final l10n = await pumpHome(tester);
      expect(_key('parking.card'), findsOneWidget);
      repo.emitError(DataFailure.network);
      await tester.pumpAndSettle();
      expect(_key('parking.card'), findsNothing);
      expect(
        find.text(l10n.parkingLoadFailed(l10n.dataErrorNetwork)),
        findsOneWidget,
      );
      await tap(tester, 'parking.retryLoad');
      expect(repo.watchCalls, 2);
      repo.emit('u1');
      await tester.pumpAndSettle();
      expect(_key('parking.card'), findsOneWidget);
    });

    testWidgets('the message is read on its own, not with the next section '
        'of Home (found with TalkBack on Android)', (tester) async {
      final handle = tester.ensureSemantics();
      seed();
      final l10n = await pumpHome(tester);
      repo.emitError(DataFailure.network);
      await tester.pumpAndSettle();
      final message = l10n.parkingLoadFailed(l10n.dataErrorNetwork);
      expect(tester.getSemantics(find.text(message)).label, message);
      handle.dispose();
    });

    testWidgets('no vehicle and no known spot: nothing', (tester) async {
      await pumpHome(tester, vehicles: []);
      repo.emitError(DataFailure.network);
      await tester.pumpAndSettle();
      expect(_key('parking.loadError'), findsNothing);
    });
  });

  group('languages, themes and accessibility (FMC §8.4, §8.5)', () {
    for (final locale in const [hebrew, english]) {
      testWidgets('${locale.languageCode} small phone, text x2 (FMC-NFR-04): '
          'button, sheet and card do not overflow', (tester) async {
        await pumpHome(
          tester,
          locale: locale,
          size: PhoneSizes.small,
          textScale: 2,
        );
        expect(tester.takeException(), isNull);
        location.accessNow = LocationAccess.deniedForever;
        await tap(tester, 'parking.parkedHere');
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(_key('parking.saveNoteOnly'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        Navigator.of(tester.element(_key('parking.sheet'))).pop();
        await tester.pumpAndSettle();
        seed(endTime: DateTime.now().add(const Duration(hours: 2)));
        repo.emit('u1');
        await tester.pumpAndSettle();
        await tester.ensureVisible(_key('parking.card'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    for (final (locale, direction) in const [
      (hebrew, TextDirection.rtl),
      (english, TextDirection.ltr),
    ]) {
      for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
        testWidgets('${locale.languageCode} ${mode.name}: button, card and '
            'sheet meet the guidelines', (tester) async {
          final handle = tester.ensureSemantics();
          final l10n = await pumpHome(tester, locale: locale, mode: mode);
          expect(
            Directionality.of(tester.element(_key('parking.parkedHere'))),
            direction,
          );
          Future<void> check() async {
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

          await check();
          expect(find.text(l10n.parkingParkedHere), findsOneWidget);

          location.accessNow = LocationAccess.deniedForever;
          await tap(tester, 'parking.parkedHere');
          await check();
          Navigator.of(tester.element(_key('parking.sheet'))).pop();
          await tester.pumpAndSettle();

          seed(endTime: DateTime.now().add(const Duration(hours: 2)));
          repo.emit('u1');
          await tester.pumpAndSettle();
          await check();
          final card = tester
              .getSemantics(find.text(l10n.parkingCardTitle))
              .getSemanticsData();
          // One item for screen readers: title, note and time, as a button.
          expect(card.label, contains(l10n.parkingCardTitle));
          expect(card.label, contains('Level -2, B14'));
          expect(card.hint, l10n.parkingCardOpen);
          expect(card.hasAction(SemanticsAction.tap), isTrue);
          expect(card.flagsCollection.isButton, isTrue);

          seed(endTime: DateTime.now().subtract(const Duration(minutes: 1)));
          repo.emit('u1');
          await tester.pumpAndSettle();
          await check();
          handle.dispose();
        });
      }
    }
  });
}
