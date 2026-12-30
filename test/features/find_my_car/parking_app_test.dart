// Find My Car in the running app (step 9): MainShell owns one
// ParkingController per account; Home opens FMC-SCR-01; the parking
// reminder notification opens it (foreground, background and cold start);
// sign-out, another account and the same device again. Service reminder
// routing and Home without Find My Car are unchanged.
// Traceability: FMC-FR-01, FR-07, FR-08, FR-14, FMC-AC-03, 13, 21,
// REM-FR-05, REM-FR-11.
import 'package:car_care/features/account/application/account_deletion.dart';
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/features/find_my_car/application/find_my_car_services.dart';
import 'package:car_care/features/find_my_car/domain/parking_notification.dart';
import 'package:car_care/features/find_my_car/domain/parking_spot.dart';
import 'package:car_care/features/find_my_car/presentation/parking_details_screen.dart';
import 'package:car_care/features/reminders/domain/reminder.dart';
import 'package:car_care/features/reminders/domain/reminder_schedule.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/formatting/calendar_date.dart';
import 'package:car_care/shared/location/geo_point.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_garage_finder.dart';
import '../../helpers/fake_notifier.dart';
import '../../helpers/fake_parking.dart';
import '../../helpers/fake_record_repositories.dart';
import '../../helpers/fake_vehicle_repository.dart';
import '../../helpers/navigation.dart';
import '../../helpers/pump_app.dart';

const Locale _en = Locale('en');
const GeoPoint _here = GeoPoint(32.0853, 34.7818);
const String _alice = 'uid-alice@example.com';
const String _bob = 'uid-bob@example.com';

Finder _key(String key) => find.byKey(Key(key));

class _UserRecord implements UserRecordStore {
  final List<String> deleted = [];

  @override
  Future<void> delete(String ownerId) async => deleted.add(ownerId);
}

class _Harness {
  _Harness({String? launchPayload, this.withFindMyCar = true})
    : notifier = FakeReminderNotifier(launchPayload: launchPayload);

  final bool withFindMyCar;
  final auth = FakeAuthRepository(initialUser: const AuthUser(uid: _alice));
  final vehicles = FakeVehicleRepository(
    initial: [
      testVehicle(id: 'v1', ownerId: _alice),
      testVehicle(id: 'v2', ownerId: _bob),
    ],
  );
  final FakeReminderNotifier notifier;
  final reminders = FakeReminderRepository();
  final repo = FakeParkingRepository();
  final markers = FakeParkingReminderMarkers();
  final location = FakeDeviceLocation(here: _here);
  final links = FakeLinkOpener();
  final userRecord = _UserRecord();
  late AppLocalizations l10n;

  /// A note-only spot of [owner] on the "server" (no map tiles needed).
  ParkingSpot seed(
    String owner, {
    String note = 'Level -2, B14',
    DateTime? endTime,
    int? reminderMinutes,
  }) => repo.server[owner] = ParkingSpot(
    savedAt: repo.nextSavedAt(),
    note: note,
    endTime: endTime,
    reminderMinutes: reminderMinutes,
  );

  /// Starts the app; the spot arrives with the first server data unless
  /// [loaded] is false.
  Future<void> start(WidgetTester tester, {bool loaded = true}) async {
    repo.emitOnWatch = loaded;
    addTearDown(auth.dispose);
    addTearDown(vehicles.dispose);
    addTearDown(notifier.dispose);
    addTearDown(repo.dispose);
    l10n = await l10nFor(_en);
    await pumpCarCareApp(
      tester,
      repository: auth,
      locale: _en,
      size: PhoneSizes.large,
      settle: loaded,
      garageServices: fakeGarageServices(
        vehicles: vehicles,
        reminders: reminders,
        notifications: notifier,
        garageFinder: fakeGarageFinder(location: location, links: links),
        userRecord: userRecord,
        findMyCar: withFindMyCar
            ? FindMyCarServices(repository: repo, markers: markers)
            : null,
      ),
    );
  }

  /// The server's data for [owner] reaches the app.
  Future<void> emit(WidgetTester tester, String owner) async {
    repo.emit(owner);
    await tester.pump();
    await tester.pumpAndSettle();
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

int _detailsScreens(WidgetTester tester) =>
    find.byType(ParkingDetailsScreen, skipOffstage: false).evaluate().length;

void main() {
  group('Home (FMC-FR-01, FR-08)', () {
    testWidgets('one controller for the account, watching its spot', (
      tester,
    ) async {
      final h = _Harness();
      await h.start(tester);
      expect(h.repo.watchedOwners, [_alice]);
      expect(_key('parking.parkedHere'), findsOneWidget);
    });

    testWidgets('FMC-AC-03: "Parked here" saves and opens FMC-SCR-01, '
        'which confirms it; back shows the card', (tester) async {
      final h = _Harness();
      await h.start(tester);
      await _tap(tester, _key('parking.parkedHere'));
      expect(h.repo.saveCalls, 1);
      expect(_detailsScreens(tester), 1);
      expect(find.text(h.l10n.parkingSaved), findsOneWidget);
      expect(find.text(h.l10n.parkingDetailsTitle), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(_detailsScreens(tester), 0);
      expect(_key('parking.card'), findsOneWidget);
    });

    testWidgets('FMC-AC-13: the card opens FMC-SCR-01 once, even when '
        'tapped twice', (tester) async {
      final h = _Harness()..seed(_alice);
      await h.start(tester);
      expect(_key('parking.card'), findsOneWidget);
      await tester.tap(_key('parking.card'));
      await tester.tap(_key('parking.card'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(_detailsScreens(tester), 1);
      expect(find.text('Level -2, B14'), findsWidgets);
      // Found: back to Home and the button returns.
      await _tap(tester, _key('parking.found'));
      await _tap(tester, _key('parking.foundConfirm'));
      expect(_detailsScreens(tester), 0);
      expect(_key('parking.parkedHere'), findsOneWidget);
    });

    testWidgets('only on Home: no other page shows Find My Car', (
      tester,
    ) async {
      final h = _Harness()..seed(_alice);
      await h.start(tester);
      for (final tab in ['myCar', 'services', 'account']) {
        await _tap(tester, _key('nav.$tab'));
        expect(find.byKey(const Key('parking.card')), findsNothing);
        expect(find.byKey(const Key('parking.parkedHere')), findsNothing);
      }
    });

    testWidgets('a build without Find My Car: Home unchanged', (tester) async {
      final h = _Harness(withFindMyCar: false)..seed(_alice);
      await h.start(tester);
      expect(_key('parking.parkedHere'), findsNothing);
      expect(_key('parking.card'), findsNothing);
      expect(h.repo.watchCalls, 0);
    });
  });

  group('the parking reminder notification (FMC-FR-07)', () {
    testWidgets('tapped while the app runs (foreground or background): '
        'opens FMC-SCR-01', (tester) async {
      final h = _Harness()..seed(_alice);
      await h.start(tester);
      h.notifier.tap(ParkingNotification.payload(_alice));
      await tester.pumpAndSettle();
      expect(_detailsScreens(tester), 1);
      expect(find.text('Level -2, B14'), findsWidgets);
    });

    testWidgets('tapped again, or with the screen open: one screen', (
      tester,
    ) async {
      final h = _Harness()..seed(_alice);
      await h.start(tester);
      h.notifier
        ..tap(ParkingNotification.payload(_alice))
        ..tap(ParkingNotification.payload(_alice));
      await tester.pumpAndSettle();
      expect(_detailsScreens(tester), 1);
      h.notifier.tap(ParkingNotification.payload(_alice));
      await tester.pumpAndSettle();
      expect(_detailsScreens(tester), 1);
      // Closed: the next tap opens it again.
      await tester.pageBack();
      await tester.pumpAndSettle();
      h.notifier.tap(ParkingNotification.payload(_alice));
      await tester.pumpAndSettle();
      expect(_detailsScreens(tester), 1);
    });

    testWidgets('the notification that started the app (cold start)', (
      tester,
    ) async {
      final h = _Harness(launchPayload: ParkingNotification.payload(_alice))
        ..seed(_alice);
      await h.start(tester);
      expect(_detailsScreens(tester), 1);
      expect(find.text('Level -2, B14'), findsWidgets);
    });

    testWidgets('cold start before the spot loaded: the screen waits for '
        'the server', (tester) async {
      final h = _Harness(launchPayload: ParkingNotification.payload(_alice))
        ..seed(_alice);
      await h.start(tester, loaded: false);
      // The route's transition (the spinner never settles).
      await tester.pump(const Duration(seconds: 1));
      expect(_detailsScreens(tester), 1);
      expect(_key('parking.detailsLoading'), findsOneWidget);
      await h.emit(tester, _alice);
      expect(find.text('Level -2, B14'), findsWidgets);
    });

    testWidgets('from another page: opens over it; back returns there', (
      tester,
    ) async {
      final h = _Harness()..seed(_alice);
      await h.start(tester);
      await _tap(tester, _key('nav.services'));
      h.notifier.tap(ParkingNotification.payload(_alice));
      await tester.pumpAndSettle();
      expect(_detailsScreens(tester), 1);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(_detailsScreens(tester), 0);
      expect(_key('parking.card'), findsNothing, reason: 'still Services');
    });

    testWidgets("another account's or a malformed payload opens nothing", (
      tester,
    ) async {
      final h = _Harness()..seed(_alice);
      await h.start(tester);
      for (final payload in [
        ParkingNotification.payload(_bob),
        'parking/',
        'parking/%E0',
        'parking/$_alice/extra',
      ]) {
        h.notifier.tap(payload);
        await tester.pumpAndSettle();
        expect(_detailsScreens(tester), 0, reason: payload);
      }
    });

    testWidgets('found already: the screen says so', (tester) async {
      final h = _Harness();
      await h.start(tester);
      h.notifier.tap(ParkingNotification.payload(_alice));
      await tester.pumpAndSettle();
      expect(find.text(h.l10n.parkingGone), findsOneWidget);
    });

    testWidgets('REM-FR-05 unchanged: a service reminder opens the reminder', (
      tester,
    ) async {
      final today = CalendarDate.today();
      final h = _Harness()
        ..reminders.seed(
          _alice,
          Reminder(
            id: 'insurance',
            vehicleId: 'v1',
            type: ReminderType.insurance,
            dueDate: DateTime(today.year, today.month, today.day + 1),
            status: ReminderStatus.active,
            sourceId: 'insuranceExpiry',
          ),
        );
      await h.start(tester);
      h.notifier.tap(
        ReminderPayload.encode(
          ownerId: _alice,
          vehicleId: 'v1',
          reminderId: 'insurance',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reminder.details')), findsOneWidget);
      expect(_detailsScreens(tester), 0);
    });

    testWidgets('Garage Finder unchanged: opened from Services', (
      tester,
    ) async {
      final h = _Harness();
      await h.start(tester);
      await openFromNav(tester, 'services.garageFinder');
      expect(find.text(h.l10n.finderTitle), findsWidgets);
    });
  });

  group('account deletion and vehicles (FMC-FR-15, FMC §6.4)', () {
    Future<void> deleteAccount(WidgetTester tester, _Harness h) async {
      await openFromNav(tester, 'accountSettings');
      final delete = find.byKey(const Key('accountSettings.delete'));
      await tester.scrollUntilVisible(
        delete,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, delete);
      await tester.enterText(
        find.byKey(const Key('accountDelete.password')),
        'secret1',
      );
      await tester.pump();
      await _tap(tester, find.byKey(const Key('accountDelete.confirm')));
    }

    testWidgets('deleting the account removes the spot, its reminder and '
        "the device's marker, then signs out", (tester) async {
      final h = _Harness();
      final spot = h.seed(
        _alice,
        endTime: DateTime.now().add(const Duration(hours: 2)),
        reminderMinutes: 15,
      );
      h.markers.markers[_alice] = ParkingReminderMarker.of(spot)!;
      await h.start(tester);
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(h.notifier.scheduled[ParkingNotification.id], isNotNull);

      await deleteAccount(tester, h);
      expect(find.text(h.l10n.accountDeleted), findsOneWidget);
      expect(h.repo.server[_alice], isNull);
      expect(h.repo.deleteCalls, 1);
      expect(h.markers.markers[_alice], isNull);
      expect(h.notifier.scheduled, isEmpty);
      expect(h.auth.currentUser, isNull);
      expect(h.repo.isWatched, isFalse);
    });

    testWidgets('a failed deletion of the spot keeps the account and says '
        'so; Find My Car works again', (tester) async {
      final h = _Harness()..seed(_alice);
      await h.start(tester);
      h.repo.failNext = DataFailure.network;
      await deleteAccount(tester, h);
      expect(find.text(h.l10n.accountDeleted), findsNothing);
      expect(h.auth.currentUser, isNotNull);
      expect(h.auth.deleteCalls, 0);
      expect(h.repo.server[_alice], isNotNull);
      expect(_key('accountDelete.error'), findsOneWidget);
      expect(find.text(h.l10n.accountDeleteNetwork), findsOneWidget);
      await tester.pump(const Duration(seconds: 5)); // the message goes
      await tester.pumpAndSettle();
      await _tap(tester, _key('nav.home'));
      await _tap(tester, _key('parking.card'));
      expect(_detailsScreens(tester), 1);
      expect(
        tester
            .widget<ButtonStyleButton>(
              find
                  .descendant(
                    of: _key('parking.found'),
                    matching: find.byWidgetPredicate(
                      (w) => w is ButtonStyleButton,
                    ),
                  )
                  .first,
            )
            .onPressed,
        isNotNull,
        reason: 'not left suspended',
      );
    });

    testWidgets('archiving and deleting the vehicle keep the spot and the '
        'card', (tester) async {
      final h = _Harness()..seed(_alice);
      await h.start(tester);
      await h.vehicles.archiveVehicle(ownerId: _alice, vehicleId: 'v1');
      await tester.pumpAndSettle();
      expect(_key('parking.card'), findsOneWidget);
      await h.vehicles.deleteVehicle(ownerId: _alice, vehicleId: 'v1');
      await tester.pumpAndSettle();
      expect(_key('parking.card'), findsOneWidget);
      expect(h.repo.deleteCalls, 0);
      expect(h.repo.server[_alice], isNotNull);
    });
  });

  group('sessions (FMC-FR-14, REM-FR-11)', () {
    DateTime inTwoHours() => DateTime.now().add(const Duration(hours: 2));

    /// A spot with a reminder chosen on this device for [owner].
    void reminderHere(_Harness h, String owner) {
      final spot = h.seed(owner, endTime: inTwoHours(), reminderMinutes: 15);
      h.markers.markers[owner] = ParkingReminderMarker.of(spot)!;
    }

    testWidgets('signing in on the device where the reminder was chosen '
        'schedules it again', (tester) async {
      final h = _Harness();
      reminderHere(h, _alice);
      await h.start(tester);
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      final scheduled = h.notifier.scheduled[ParkingNotification.id];
      expect(scheduled, isNotNull);
      expect(scheduled!.payload, ParkingNotification.payload(_alice));
      expect(scheduled.texts.title, h.l10n.parkingNotificationTitle);
      expect(scheduled.texts.body, h.l10n.parkingNotificationBody(15));
      expect(scheduled.texts.body, isNot(contains('B14')), reason: 'no note');
    });

    testWidgets('sign-out: FMC-SCR-01 closes, the reminder is cancelled and '
        'not scheduled again; signing in again restores it', (tester) async {
      final h = _Harness();
      reminderHere(h, _alice);
      await h.start(tester);
      h.notifier.tap(ParkingNotification.payload(_alice));
      await tester.pumpAndSettle();
      expect(_detailsScreens(tester), 1);

      await h.auth.signOut();
      await tester.pumpAndSettle();
      expect(_detailsScreens(tester), 0);
      expect(h.notifier.cancelAllCalls, 1);
      expect(h.repo.isWatched, isFalse, reason: 'controller disposed');
      // Late server data after sign-out schedules nothing.
      h.repo.emit(_alice);
      await tester.pumpAndSettle();
      expect(h.notifier.scheduled, isEmpty);
      expect(h.markers.markers[_alice], isNotNull, reason: 'kept on device');

      await h.auth.signIn(email: 'alice@example.com', password: 'x');
      await tester.pumpAndSettle();
      await h.emit(tester, _alice);
      expect(h.repo.watchedOwners, [_alice, _alice]);
      expect(h.notifier.scheduled[ParkingNotification.id], isNotNull);
    });

    testWidgets('another account: its own spot; the first account\'s '
        'reminder is not shown', (tester) async {
      final h = _Harness();
      reminderHere(h, _alice);
      h.seed(_bob, note: 'Bob P3');
      await h.start(tester);
      await h.auth.signOut();
      await tester.pumpAndSettle();
      await h.auth.signIn(email: 'bob@example.com', password: 'x');
      await tester.pumpAndSettle();
      await h.emit(tester, _bob);
      expect(h.repo.watchedOwners, [_alice, _bob]);
      expect(h.notifier.scheduled, isEmpty);
      expect(find.text('Bob P3'), findsOneWidget);
      // Alice's notification opens nothing for Bob.
      h.notifier.tap(ParkingNotification.payload(_alice));
      await tester.pumpAndSettle();
      expect(_detailsScreens(tester), 0);
      h.notifier.tap(ParkingNotification.payload(_bob));
      await tester.pumpAndSettle();
      expect(_detailsScreens(tester), 1);
    });
  });
}
