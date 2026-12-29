// FMC-SCR-01 "Where I parked". Traceability: FMC-FR-03, FR-05 to FR-13,
// FMC-AC-05, 08 to 12, 14 to 20, FMC §8.3 to §8.5.
import 'dart:async';
import 'dart:typed_data';

import 'package:car_care/app/theme.dart';
import 'package:car_care/features/find_my_car/application/parking_controller.dart';
import 'package:car_care/features/find_my_car/application/parking_notifications.dart';
import 'package:car_care/features/find_my_car/domain/parking_notification.dart';
import 'package:car_care/features/find_my_car/domain/parking_spot.dart';
import 'package:car_care/features/find_my_car/presentation/parking_details_screen.dart';
import 'package:car_care/features/find_my_car/presentation/parking_texts.dart';
import 'package:car_care/features/reminders/application/reminder_notifier.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/links/link_opener.dart';
import 'package:car_care/shared/location/device_location.dart';
import 'package:car_care/shared/location/geo_point.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_garage_finder.dart';
import '../../helpers/fake_notifier.dart';
import '../../helpers/fake_parking.dart';
import '../../helpers/pump_app.dart';

const GeoPoint car = GeoPoint(32.0853, 34.7818);

/// About 120 m north of the car.
const GeoPoint near = GeoPoint(32.0864, 34.7818);

/// About 2.4 km north of the car.
const GeoPoint far = GeoPoint(32.1069, 34.7818);

const Locale hebrew = Locale('he');
const Locale english = Locale('en');

/// "Now" for the screen and the controller.
final DateTime now = DateTime(2026, 12, 29, 17, 30);

Finder _key(String key) => find.byKey(Key(key));

/// Transparent tiles: no network in tests.
class _BlankTiles extends TileProvider {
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
class _FailingTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(Uint8List.fromList(const [0, 1, 2, 3]));
}

void main() {
  late FakeParkingRepository repo;
  late FakeDeviceLocation location;
  late FakeLinkOpener links;
  late FakeReminderNotifier notifier;
  late ParkingController parking;
  late GlobalKey<NavigatorState> navigator;

  setUp(() {
    repo = FakeParkingRepository();
    location = FakeDeviceLocation(here: near);
    links = FakeLinkOpener();
    notifier = FakeReminderNotifier();
    navigator = GlobalKey<NavigatorState>();
  });

  tearDown(() => repo.dispose());

  /// A spot on the "server".
  ParkingSpot seed({
    String? note = 'Level -2, B14',
    DateTime? endTime,
    int? reminderMinutes,
    bool withLocation = true,
    double? accuracy = 8,
  }) => repo.server['u1'] = ParkingSpot(
    savedAt: repo.nextSavedAt(),
    location: withLocation ? car : null,
    accuracyMeters: withLocation ? accuracy : null,
    note: note,
    endTime: endTime,
    reminderMinutes: reminderMinutes,
  );

  /// SCR-01 pushed over a blank page; the spot loads unless [loaded] is
  /// false.
  Future<AppLocalizations> pumpDetails(
    WidgetTester tester, {
    Locale locale = hebrew,
    ThemeMode mode = ThemeMode.light,
    bool loaded = true,
    bool justSaved = false,
    TileProvider? tiles,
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
    final notifications = ParkingNotifications(
      notifier: notifier,
      markers: FakeParkingReminderMarkers(),
      clock: () => now,
    )..updateTexts(FakeParkingNotificationTexts());
    parking = ParkingController(
      ownerId: 'u1',
      repository: repo,
      location: location,
      notifications: notifications,
      clock: () => now,
      locationTimeout: const Duration(milliseconds: 50),
    )..start();
    addTearDown(parking.dispose);
    if (loaded) repo.emit('u1');
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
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
        home: const Scaffold(body: Text('home')),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => ParkingDetailsScreen(
            parking: parking,
            location: location,
            links: links,
            justSaved: justSaved,
            clock: () => now,
            tileProvider: tiles ?? _BlankTiles(),
            locationTimeout: const Duration(milliseconds: 50),
          ),
        ),
      ),
    );
    if (loaded) {
      await tester.pumpAndSettle();
    } else {
      // The progress indicator never settles.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }
    return l10nFor(locale);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) =>
      tap(tester, _key(key));

  bool enabled(WidgetTester tester, String key) {
    final widget = tester.widget(_key(key));
    if (widget is ChoiceChip) return widget.onSelected != null;
    return tester
            .widget<ButtonStyleButton>(
              find
                  .descendant(
                    of: _key(key),
                    matching: find.byWidgetPredicate(
                      (w) => w is ButtonStyleButton,
                    ),
                  )
                  .first,
            )
            .onPressed !=
        null;
  }

  String noteText(WidgetTester tester) =>
      tester.widget<TextField>(_key('parking.editNote')).controller!.text;

  group('loading and offline viewing (FMC-FR-11)', () {
    testWidgets('loading: a labelled progress indicator, nothing else', (
      tester,
    ) async {
      seed();
      final l10n = await pumpDetails(tester, loaded: false);
      expect(_key('parking.detailsLoading'), findsOneWidget);
      expect(find.bySemanticsLabel(l10n.parkingLoading), findsOneWidget);
      expect(find.byType(FlutterMap), findsNothing);
      repo.emit('u1');
      await tester.pumpAndSettle();
      expect(_key('parking.detailsLoading'), findsNothing);
      expect(find.byType(FlutterMap), findsOneWidget);
    });

    testWidgets('FMC-AC-18: without the server: a message and retry, no '
        'cached spot', (tester) async {
      seed();
      final l10n = await pumpDetails(tester, loaded: false);
      repo.emitError(DataFailure.network);
      await tester.pumpAndSettle();
      expect(_key('parking.detailsLoadError'), findsOneWidget);
      expect(
        find.text(l10n.parkingLoadFailed(l10n.dataErrorNetwork)),
        findsOneWidget,
      );
      expect(find.byType(FlutterMap), findsNothing);
      expect(find.text('Level -2, B14'), findsNothing);
      final watches = repo.watchCalls;
      await tester.tap(_key('parking.detailsRetry'));
      await tester.pump();
      expect(repo.watchCalls, watches + 1);
      expect(_key('parking.detailsLoading'), findsOneWidget);
      repo.emit('u1');
      await tester.pumpAndSettle();
      expect(find.byType(FlutterMap), findsOneWidget);
    });

    testWidgets('found on another device: says so', (tester) async {
      seed();
      final l10n = await pumpDetails(tester);
      repo.server['u1'] = null;
      repo.emit('u1');
      await tester.pumpAndSettle();
      expect(find.text(l10n.parkingGone), findsOneWidget);
      expect(_key('parking.found'), findsNothing);
    });

    testWidgets('FMC §8.3: opened right after saving: confirms it', (
      tester,
    ) async {
      seed();
      final l10n = await pumpDetails(tester, justSaved: true);
      expect(find.text(l10n.parkingSaved), findsOneWidget);
    });
  });

  group('the map and the distance (FMC-FR-03, FR-09)', () {
    testWidgets('FMC-AC-09: the car, the user, the distance in metres and '
        'the map credit', (tester) async {
      final handle = tester.ensureSemantics();
      seed();
      final l10n = await pumpDetails(tester);
      expect(find.byType(FlutterMap), findsOneWidget);
      expect(_key('parking.markerCar'), findsOneWidget);
      expect(_key('parking.markerYou'), findsOneWidget);
      expect(_key('parking.mapCredit'), findsOneWidget);
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
      // The map's label, then its credit.
      expect(
        find.bySemanticsLabel(
          RegExp('^${RegExp.escape(l10n.parkingMapLabel)}'),
        ),
        findsOneWidget,
      );
      final meters = near.distanceTo(car);
      expect(meters, inInclusiveRange(100, 140));
      expect(
        find.text(l10n.parkingDistance(l10n.parkingDistanceText(meters))),
        findsOneWidget,
      );
      expect(find.textContaining('${meters.round()}'), findsOneWidget);
      expect(location.preciseReads, 1);
      handle.dispose();
    });

    testWidgets('tiles that cannot load: the map says what still works', (
      tester,
    ) async {
      seed();
      final l10n = await pumpDetails(tester, tiles: _FailingTiles());
      await tester.pumpAndSettle();
      expect(_key('parking.mapUnavailable'), findsOneWidget);
      expect(find.text(l10n.parkingMapUnavailable), findsOneWidget);
      expect(_key('parking.markerCar'), findsOneWidget);
      expect(_key('parking.distance'), findsOneWidget);
      expect(_key('parking.navigate'), findsOneWidget);
    });

    testWidgets('tiles that load: no such message', (tester) async {
      seed();
      await pumpDetails(tester);
      expect(_key('parking.mapUnavailable'), findsNothing);
    });

    for (final locale in [hebrew, english]) {
      testWidgets('the legend names both markers '
          '(${locale.languageCode})', (tester) async {
        final handle = tester.ensureSemantics();
        seed();
        final l10n = await pumpDetails(tester, locale: locale);
        expect(_key('parking.legend'), findsOneWidget);
        expect(
          find.descendant(
            of: _key('parking.legendYou'),
            matching: find.text(l10n.parkingMarkerYou),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _key('parking.legendCar'),
            matching: find.text(l10n.parkingLegendCar),
          ),
          findsOneWidget,
        );
        // Below the map, not over it.
        expect(
          tester.getTopLeft(_key('parking.legend')).dy,
          greaterThan(tester.getBottomLeft(find.byType(FlutterMap)).dy),
        );
        // Read once, on the markers; the legend adds no second reading.
        expect(find.bySemanticsLabel(l10n.parkingMarkerYou), findsOneWidget);
        expect(find.bySemanticsLabel(l10n.parkingLegendCar), findsNothing);
        handle.dispose();
      });
    }

    testWidgets('the legend lists only the markers shown', (tester) async {
      location.accessNow = LocationAccess.deniedForever;
      seed();
      final l10n = await pumpDetails(tester);
      expect(_key('parking.legendYou'), findsNothing);
      expect(find.text(l10n.parkingMarkerYou), findsNothing);
      expect(_key('parking.legendCar'), findsOneWidget);
    });

    testWidgets('far away: kilometres, one decimal', (tester) async {
      location.here = far;
      seed();
      await pumpDetails(tester, locale: english);
      final text = tester
          .widget<Text>(
            find.descendant(
              of: _key('parking.distance'),
              matching: find.byType(Text),
            ),
          )
          .data!;
      expect(text, contains('2.4'));
      expect(text, contains('km'));
    });

    testWidgets('not allowed yet: explained, no user marker, no distance; '
        'allowing shows them', (tester) async {
      location
        ..accessNow = LocationAccess.denied
        ..afterRequest = LocationAccess.granted;
      seed();
      final l10n = await pumpDetails(tester);
      expect(find.text(l10n.parkingYouExplain), findsOneWidget);
      expect(_key('parking.markerYou'), findsNothing);
      expect(_key('parking.distance'), findsNothing);
      expect(_key('parking.markerCar'), findsOneWidget);
      expect(location.preciseReads, 0);
      await tapKey(tester, 'parking.youAllow');
      expect(location.requests, 1);
      expect(_key('parking.markerYou'), findsOneWidget);
      expect(_key('parking.distance'), findsOneWidget);
    });

    testWidgets('declined for good: settings; never an invented location', (
      tester,
    ) async {
      location.accessNow = LocationAccess.deniedForever;
      seed();
      final l10n = await pumpDetails(tester);
      expect(find.text(l10n.parkingYouDenied), findsOneWidget);
      expect(_key('parking.markerYou'), findsNothing);
      expect(_key('parking.distance'), findsNothing);
      await tapKey(tester, 'parking.youSettings');
      expect(location.openedSettings, [LocationAccess.deniedForever]);
      // Back from the settings with the location allowed.
      location.accessNow = LocationAccess.granted;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(_key('parking.markerYou'), findsOneWidget);
    });

    testWidgets('location off on the device: settings', (tester) async {
      location.accessNow = LocationAccess.servicesOff;
      seed();
      final l10n = await pumpDetails(tester);
      expect(find.text(l10n.parkingYouOff), findsOneWidget);
      expect(_key('parking.markerYou'), findsNothing);
      await tapKey(tester, 'parking.youSettings');
      expect(location.openedSettings, [LocationAccess.servicesOff]);
    });

    testWidgets('no location in time: retry, no user marker', (tester) async {
      location.here = null;
      seed();
      final l10n = await pumpDetails(tester);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.text(l10n.parkingYouTimeout), findsOneWidget);
      expect(_key('parking.markerYou'), findsNothing);
      expect(_key('parking.distance'), findsNothing);
      location.here = near;
      await tapKey(tester, 'parking.youRetry');
      expect(_key('parking.markerYou'), findsOneWidget);
    });

    testWidgets('FMC-AC-05: worse than 50 m: the approximate warning', (
      tester,
    ) async {
      seed(accuracy: 80);
      final l10n = await pumpDetails(tester);
      expect(_key('parking.approximate'), findsOneWidget);
      expect(find.text(l10n.parkingApproximate), findsOneWidget);
    });

    testWidgets('50 m or better, or unknown (D5): no warning', (tester) async {
      seed(accuracy: 50);
      await pumpDetails(tester);
      expect(_key('parking.approximate'), findsNothing);
      seed(accuracy: null);
      repo.emit('u1');
      await tester.pumpAndSettle();
      expect(_key('parking.approximate'), findsNothing);
    });

    testWidgets('FMC-AC-16: a note-only spot: no map, distance or route', (
      tester,
    ) async {
      seed(withLocation: false, note: 'Gate 3');
      await pumpDetails(tester);
      expect(find.byType(FlutterMap), findsNothing);
      expect(_key('parking.distance'), findsNothing);
      expect(_key('parking.navigate'), findsNothing);
      expect(_key('parking.youExplain'), findsNothing);
      expect(_key('parking.summaryNote'), findsOneWidget);
      expect(find.text('Gate 3'), findsWidgets);
      expect(location.preciseReads, 0, reason: 'nothing to measure to');
    });
  });

  group('walking directions (FMC-FR-10)', () {
    testWidgets('FMC-AC-10: Google Maps walking directions to the car', (
      tester,
    ) async {
      seed();
      await pumpDetails(tester);
      await tapKey(tester, 'parking.navigate');
      expect(links.web, hasLength(1));
      final uri = links.web.single;
      expect(uri.host, 'www.google.com');
      expect(uri.path, '/maps/dir/');
      expect(uri.queryParameters['api'], '1');
      expect(uri.queryParameters['travelmode'], 'walking');
      expect(
        uri.queryParameters['destination'],
        '${car.latitude},${car.longitude}',
      );
      expect(_key('parking.linkMessage'), findsNothing);
    });

    testWidgets('offline or no app: a message', (tester) async {
      seed();
      final l10n = await pumpDetails(tester);
      links.result = LinkResult.offline;
      await tapKey(tester, 'parking.navigate');
      expect(find.text(l10n.parkingNavigateOffline), findsOneWidget);
      links.result = LinkResult.failed;
      await tapKey(tester, 'parking.navigate');
      expect(find.text(l10n.parkingNavigateFailed), findsOneWidget);
    });
  });

  group('the details (FMC-FR-08)', () {
    testWidgets('the time saved, the note and the time left', (tester) async {
      final spot = seed(endTime: now.add(const Duration(minutes: 45)));
      final l10n = await pumpDetails(tester, locale: english);
      expect(
        find.text(l10n.parkingSavedAt(l10n.parkingDateTime(spot.savedAt, now))),
        findsOneWidget,
      );
      expect(_key('parking.summaryNote'), findsOneWidget);
      expect(_key('parking.summaryTimeLeft'), findsOneWidget);
      expect(
        find.textContaining(
          l10n.parkingTimeLeft(
            l10n.parkingDuration(const Duration(minutes: 45)),
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('FMC-AC-14: an ended parking says so and stays editable', (
      tester,
    ) async {
      seed(endTime: now.subtract(const Duration(minutes: 5)));
      final l10n = await pumpDetails(tester);
      expect(_key('parking.summaryEnded'), findsOneWidget);
      expect(find.text(l10n.parkingTimeEnded), findsOneWidget);
      await tester.enterText(_key('parking.editNote'), 'B15');
      await tester.pump();
      await tapKey(tester, 'parking.saveChanges');
      expect(repo.updateCalls, 1);
      expect(repo.server['u1']!.note, 'B15');
    });
  });

  group('editing (FMC-FR-05 to FR-07)', () {
    testWidgets('FMC-AC-15: the note is changed once the server confirmed', (
      tester,
    ) async {
      seed();
      final l10n = await pumpDetails(tester);
      expect(enabled(tester, 'parking.saveChanges'), isFalse, reason: 'clean');
      await tester.enterText(_key('parking.editNote'), '  Level -3  ');
      await tester.pump();
      expect(enabled(tester, 'parking.saveChanges'), isTrue);
      await tapKey(tester, 'parking.saveChanges');
      expect(repo.updateCalls, 1);
      expect(repo.server['u1']!.note, 'Level -3');
      expect(find.text(l10n.parkingChangesSaved), findsOneWidget);
      expect(enabled(tester, 'parking.saveChanges'), isFalse);
    });

    testWidgets('FMC-AC-08: no more than 100 units, an emoji not split', (
      tester,
    ) async {
      seed();
      await pumpDetails(tester);
      await tester.enterText(_key('parking.editNote'), 'ב' * 101);
      await tester.pump();
      expect(noteText(tester), 'ב' * 100);
      expect(find.textContaining('100/100'), findsOneWidget);
      // 99 units: an emoji (2 units) does not fit and is not split.
      await tester.enterText(_key('parking.editNote'), 'ב' * 99);
      await tester.pump();
      await tester.enterText(_key('parking.editNote'), '${'ב' * 99}😀');
      await tester.pump();
      expect(noteText(tester), 'ב' * 99);
      await tapKey(tester, 'parking.saveChanges');
      expect(repo.server['u1']!.note, 'ב' * 99);
    });

    testWidgets('a note-only spot keeps a note: required', (tester) async {
      seed(withLocation: false, note: 'Gate 3');
      final l10n = await pumpDetails(tester);
      await tester.enterText(_key('parking.editNote'), '');
      await tester.pump();
      await tapKey(tester, 'parking.saveChanges');
      expect(find.text(l10n.parkingNoteRequired), findsOneWidget);
      expect(repo.updateCalls, 0);
    });

    testWidgets('FMC-AC-18: offline: not changed, input kept, then retried', (
      tester,
    ) async {
      seed();
      final l10n = await pumpDetails(tester);
      await tester.enterText(_key('parking.editNote'), 'B20');
      await tester.pump();
      repo.failNext = DataFailure.network;
      await tapKey(tester, 'parking.saveChanges');
      expect(
        find.text(l10n.parkingChangesFailed(l10n.dataErrorNetwork)),
        findsOneWidget,
      );
      expect(noteText(tester), 'B20', reason: 'kept');
      expect(repo.server['u1']!.note, 'Level -2, B14');
      await tapKey(tester, 'parking.saveChanges');
      expect(repo.server['u1']!.note, 'B20');
      expect(_key('parking.editError'), findsNothing);
    });

    testWidgets('a change from another device does not replace the input', (
      tester,
    ) async {
      final spot = seed();
      await pumpDetails(tester);
      await tester.enterText(_key('parking.editNote'), 'Mine');
      await tester.pump();
      repo.server['u1'] = spot.copyWith(note: 'Theirs');
      repo.emit('u1');
      await tester.pumpAndSettle();
      expect(noteText(tester), 'Mine');
      expect(find.text('Theirs'), findsOneWidget, reason: 'in the summary');
    });

    testWidgets('replaced on another device: the form shows the new spot', (
      tester,
    ) async {
      seed();
      await pumpDetails(tester);
      await tester.enterText(_key('parking.editNote'), 'For the old spot');
      await tester.pump();
      seed(note: 'New spot');
      repo.emit('u1');
      await tester.pumpAndSettle();
      expect(noteText(tester), 'New spot');
    });

    testWidgets('a change from another device fills a clean form', (
      tester,
    ) async {
      final spot = seed();
      await pumpDetails(tester);
      repo.server['u1'] = spot.copyWith(note: 'Theirs');
      repo.emit('u1');
      await tester.pumpAndSettle();
      expect(noteText(tester), 'Theirs');
    });

    testWidgets('FMC-AC-17: an end time with the 15-minute reminder '
        'preselected; the reminder is scheduled here', (tester) async {
      notifier.current = NotificationPermission.notRequested;
      seed();
      final l10n = await pumpDetails(tester);
      expect(_key('parking.reminder.15'), findsNothing, reason: 'no end time');
      await tapKey(tester, 'parking.setEndTime');
      final material = MaterialLocalizations.of(
        tester.element(find.byType(Dialog)),
      );
      await tap(tester, find.text(material.okButtonLabel));
      expect(_key('parking.endTimeValue'), findsOneWidget);
      expect(
        tester.widget<ChoiceChip>(_key('parking.reminder.15')).selected,
        isTrue,
      );
      await tapKey(tester, 'parking.saveChanges');
      final saved = repo.server['u1']!;
      // An hour from now, to the next 5 minutes.
      expect(saved.endTime, DateTime(2026, 12, 29, 18, 30));
      expect(saved.reminderMinutes, 15);
      expect(notifier.requestCalls, 1, reason: 'asked in context');
      await tester.pumpAndSettle();
      expect(notifier.scheduled.keys, contains(ParkingNotification.id));
      expect(find.text(l10n.parkingChangesSaved), findsOneWidget);
    });

    testWidgets('FMC-AC-19: options already due are disabled', (tester) async {
      seed(endTime: now.add(const Duration(minutes: 12)));
      final l10n = await pumpDetails(tester);
      expect(enabled(tester, 'parking.reminder.5'), isTrue);
      expect(enabled(tester, 'parking.reminder.10'), isTrue);
      expect(enabled(tester, 'parking.reminder.15'), isFalse);
      expect(enabled(tester, 'parking.reminder.30'), isFalse);
      expect(find.text(l10n.parkingReminderPassedHint), findsOneWidget);
      await tapKey(tester, 'parking.reminder.15');
      expect(
        tester.widget<ChoiceChip>(_key('parking.reminder.15')).selected,
        isFalse,
      );
      await tapKey(tester, 'parking.reminder.10');
      await tapKey(tester, 'parking.saveChanges');
      expect(repo.server['u1']!.reminderMinutes, 10);
    });

    testWidgets('notifications not allowed: the end time is kept, and said', (
      tester,
    ) async {
      notifier.current = NotificationPermission.denied;
      seed(endTime: now.add(const Duration(hours: 1)));
      final l10n = await pumpDetails(tester);
      await tapKey(tester, 'parking.reminder.30');
      await tapKey(tester, 'parking.saveChanges');
      expect(repo.server['u1']!.reminderMinutes, 30);
      expect(find.text(l10n.parkingReminderNotAllowed), findsOneWidget);
      expect(notifier.scheduled, isEmpty);
    });

    testWidgets('removing the end time removes the reminder', (tester) async {
      seed(endTime: now.add(const Duration(hours: 1)), reminderMinutes: 15);
      final l10n = await pumpDetails(tester);
      await tapKey(tester, 'parking.removeEndTime');
      expect(find.text(l10n.parkingEndTimeNone), findsOneWidget);
      expect(_key('parking.reminder.15'), findsNothing);
      await tapKey(tester, 'parking.saveChanges');
      expect(repo.server['u1']!.endTime, isNull);
      expect(repo.server['u1']!.reminderMinutes, isNull);
    });

    testWidgets('while saving: everything waits, saved once', (tester) async {
      seed();
      await pumpDetails(tester);
      await tester.enterText(_key('parking.editNote'), 'B30');
      await tester.pump();
      repo.hold = Completer();
      await tester.ensureVisible(_key('parking.saveChanges'));
      await tester.pumpAndSettle();
      await tester.tap(_key('parking.saveChanges'));
      await tester.pump();
      await tester.tap(_key('parking.saveChanges'), warnIfMissed: false);
      await tester.pump();
      expect(enabled(tester, 'parking.found'), isFalse);
      expect(enabled(tester, 'parking.parkedElsewhere'), isFalse);
      expect(enabled(tester, 'parking.navigate'), isFalse);
      repo.hold!.complete();
      repo.hold = null;
      await tester.pumpAndSettle();
      expect(repo.updateCalls, 1);
      expect(enabled(tester, 'parking.found'), isTrue);
    });
  });

  group('Found (FMC-FR-12)', () {
    testWidgets('FMC-AC-12: removed with its reminder; back to Home', (
      tester,
    ) async {
      notifier.current = NotificationPermission.granted;
      seed(endTime: now.add(const Duration(hours: 1)));
      await pumpDetails(tester);
      await tapKey(tester, 'parking.reminder.15');
      await tapKey(tester, 'parking.saveChanges');
      expect(notifier.scheduled.keys, contains(ParkingNotification.id));
      await tapKey(tester, 'parking.found');
      expect(repo.deleteCalls, 1);
      expect(repo.server['u1'], isNull);
      expect(notifier.cancelled, contains(ParkingNotification.id));
      expect(find.byType(ParkingDetailsScreen), findsNothing);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('offline: kept, with a message', (tester) async {
      seed();
      final l10n = await pumpDetails(tester);
      repo.failNext = DataFailure.network;
      await tapKey(tester, 'parking.found');
      expect(
        find.text(l10n.parkingFoundFailed(l10n.dataErrorNetwork)),
        findsOneWidget,
      );
      expect(repo.server['u1'], isNotNull);
      expect(find.byType(ParkingDetailsScreen), findsOneWidget);
    });

    testWidgets('a double tap deletes once', (tester) async {
      seed();
      await pumpDetails(tester);
      repo.hold = Completer();
      await tester.ensureVisible(_key('parking.found'));
      await tester.pumpAndSettle();
      await tester.tap(_key('parking.found'));
      await tester.pump();
      await tester.tap(_key('parking.found'), warnIfMissed: false);
      await tester.pump();
      repo.hold!.complete();
      repo.hold = null;
      await tester.pumpAndSettle();
      expect(repo.deleteCalls, 1);
    });
  });

  group('Parked somewhere new (FMC-FR-13)', () {
    testWidgets('FMC-AC-11: confirmed first; cancelling keeps the spot', (
      tester,
    ) async {
      final spot = seed();
      final l10n = await pumpDetails(tester);
      await tapKey(tester, 'parking.parkedElsewhere');
      expect(find.text(l10n.parkingReplaceTitle), findsOneWidget);
      expect(find.text(l10n.parkingReplaceBody), findsOneWidget);
      await tapKey(tester, 'parking.replaceCancel');
      expect(repo.saveCalls, 0);
      expect(repo.server['u1'], spot);
    });

    testWidgets('FMC-AC-11: confirmed: replaced by the location here', (
      tester,
    ) async {
      final spot = seed(endTime: now.add(const Duration(hours: 1)));
      final l10n = await pumpDetails(tester);
      location.here = far;
      await tapKey(tester, 'parking.parkedElsewhere');
      await tapKey(tester, 'parking.replaceConfirm');
      expect(repo.saveCalls, 1);
      final next = repo.server['u1']!;
      expect(next.savedAt, isNot(spot.savedAt));
      expect(next.location, far);
      expect(next.endTime, isNull);
      expect(find.text(l10n.parkingSaved), findsOneWidget);
      // The form shows the new spot.
      expect(noteText(tester), isEmpty);
      expect(find.text(l10n.parkingEndTimeNone), findsOneWidget);
    });

    testWidgets('replaced here: the distance is from where the user is now, '
        'not from where the screen was opened (found on Android)', (
      tester,
    ) async {
      seed();
      final l10n = await pumpDetails(tester);
      expect(
        find.text(
          l10n.parkingDistance(l10n.parkingDistanceText(near.distanceTo(car))),
        ),
        findsOneWidget,
      );
      location.here = far;
      await tapKey(tester, 'parking.parkedElsewhere');
      await tapKey(tester, 'parking.replaceConfirm');
      expect(repo.server['u1']!.location, far);
      expect(
        find.text(l10n.parkingDistance(l10n.parkingDistanceText(0))),
        findsOneWidget,
      );
      expect(_key('parking.markerYou'), findsOneWidget);
    });

    testWidgets('without a location: the sheet, with a note-only save', (
      tester,
    ) async {
      seed();
      await pumpDetails(tester);
      location.accessNow = LocationAccess.deniedForever;
      await tapKey(tester, 'parking.parkedElsewhere');
      await tapKey(tester, 'parking.replaceConfirm');
      expect(_key('parking.sheet'), findsOneWidget);
      expect(repo.saveCalls, 0);
      await tester.enterText(_key('parking.note'), 'Gate 9');
      await tapKey(tester, 'parking.saveNoteOnly');
      expect(repo.saveCalls, 1);
      expect(repo.server['u1']!.hasLocation, isFalse);
      expect(find.byType(FlutterMap), findsNothing);
    });

    testWidgets('offline: the spot is kept, with a message', (tester) async {
      final spot = seed();
      final l10n = await pumpDetails(tester);
      repo.failNext = DataFailure.network;
      await tapKey(tester, 'parking.parkedElsewhere');
      await tapKey(tester, 'parking.replaceConfirm');
      expect(
        find.text(l10n.parkingSaveFailed(l10n.dataErrorNetwork)),
        findsOneWidget,
      );
      expect(repo.server['u1'], spot);
    });
  });

  group('languages, themes and accessibility (FMC §8.4, §8.5)', () {
    for (final locale in [hebrew, english]) {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        testWidgets('${locale.languageCode} ${mode.name}: meets the '
            'guidelines', (tester) async {
          final handle = tester.ensureSemantics();
          seed(endTime: now.add(const Duration(minutes: 40)), accuracy: 80);
          await pumpDetails(tester, locale: locale, mode: mode);
          expect(
            Directionality.of(tester.element(_key('parking.details'))),
            locale == hebrew ? TextDirection.rtl : TextDirection.ltr,
          );
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          handle.dispose();
        });
      }
    }

    for (final locale in [hebrew, english]) {
      testWidgets('${locale.languageCode} small phone, text x2 (FMC-NFR-04): '
          'nothing overflows; still meets the guidelines', (tester) async {
        final handle = tester.ensureSemantics();
        seed(endTime: now.add(const Duration(minutes: 12)), accuracy: 80);
        await pumpDetails(
          tester,
          locale: locale,
          size: PhoneSizes.small,
          textScale: 2,
        );
        expect(tester.takeException(), isNull);
        for (final key in [
          'parking.distance',
          'parking.navigate',
          'parking.reminder.5',
          'parking.saveChanges',
          'parking.found',
          'parking.parkedElsewhere',
        ]) {
          await tester.ensureVisible(_key(key));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: key);
        }
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });
    }

    testWidgets('the markers have labels', (tester) async {
      final handle = tester.ensureSemantics();
      seed();
      final l10n = await pumpDetails(tester);
      expect(find.bySemanticsLabel(l10n.parkingMarkerCar), findsOneWidget);
      expect(find.bySemanticsLabel(l10n.parkingMarkerYou), findsOneWidget);
      handle.dispose();
    });

    for (final locale in [hebrew, english]) {
      testWidgets('each block is read on its own; the note field is only the '
          'note (found with TalkBack on Android, '
          '${locale.languageCode})', (tester) async {
        final handle = tester.ensureSemantics();
        seed(endTime: now.add(const Duration(minutes: 40)));
        final l10n = await pumpDetails(tester, locale: locale);
        final distance = l10n.parkingDistance(
          l10n.parkingDistanceText(near.distanceTo(car)),
        );
        final field = tester.getSemantics(_key('parking.editNote'));
        expect(field.flagsCollection.isTextField, isTrue);
        expect(field.flagsCollection.isHeader, isFalse);
        expect(field.label, l10n.parkingNoteLabel);
        for (final other in [
          distance,
          l10n.parkingDetailsSection,
          l10n.parkingEndTimeLabel,
          l10n.parkingReminderLabel,
        ]) {
          expect(field.label, isNot(contains(other)));
        }
        // The heading alone is a heading; the end time is read with its label.
        final header = tester.getSemantics(
          find.text(l10n.parkingDetailsSection),
        );
        expect(header.flagsCollection.isHeader, isTrue);
        expect(header.label, l10n.parkingDetailsSection);
        expect(tester.getSemantics(find.text(distance)).label, distance);
        expect(
          tester.getSemantics(_key('parking.endTimeValue')).label,
          startsWith(l10n.parkingEndTimeLabel),
        );
        handle.dispose();
      });
    }
  });
}
