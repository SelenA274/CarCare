// End-to-end tests of Find My Car against LOCAL Firebase emulators: the real
// FirestoreParkingRepository, the real firestore.rules and the real app,
// on an Android device or emulator. No real account or production data is
// touched.
//
// The device location, the notifications and the link opener are fakes:
// the system's permission dialogs and Google Maps can't be driven from a
// Flutter test. They are covered by the manual device checklist in
// docs/features/FMC-find-my-car.md §5.1.
//
// Run against the ISOLATED emulator instance (separate ports; started and
// stopped by the command; the manual-testing emulator on 9099/8080 is never
// touched). `flutter test` installs the app on the device, replacing an
// installed copy, and uninstalls it afterwards.
//   firebase emulators:exec --config firebase.isolated.json \
//     --project carcare-f449a --only auth,firestore \
//     "flutter test integration_test/find_my_car_flow_test.dart -d <android-emulator-id>"
//
// Traceability: FMC-AC-03, 08, 13, 15, 16, 17, 18, 19, 21, 22, 24, 25.
import 'dart:convert';
import 'dart:io';

import 'package:car_care/app/app.dart';
import 'package:car_care/features/account/application/account_deletion.dart';
import 'package:car_care/features/account/data/firestore_user_record_store.dart';
import 'package:car_care/features/account/data/firestore_user_settings_repository.dart';
import 'package:car_care/features/auth/data/firebase_auth_repository.dart';
import 'package:car_care/features/expenses/data/firestore_expense_repository.dart';
import 'package:car_care/features/find_my_car/application/find_my_car_services.dart';
import 'package:car_care/features/find_my_car/application/parking_account_cleanup.dart';
import 'package:car_care/features/find_my_car/data/firestore_parking_repository.dart';
import 'package:car_care/features/find_my_car/domain/parking_notification.dart';
import 'package:car_care/features/find_my_car/domain/parking_spot.dart';
import 'package:car_care/features/fuel/data/firestore_charging_repository.dart';
import 'package:car_care/features/fuel/data/firestore_fuel_repository.dart';
import 'package:car_care/features/garage_finder/application/garage_finder_controller.dart';
import 'package:car_care/features/garage_finder/data/asset_garage_directory_source.dart';
import 'package:car_care/features/maintenance/data/firestore_maintenance_repository.dart';
import 'package:car_care/features/reminders/data/firestore_reminder_repository.dart';
import 'package:car_care/features/station_finder/application/station_finder_controller.dart';
import 'package:car_care/features/station_finder/data/asset_station_directory_source.dart';
import 'package:car_care/features/vehicles/application/garage_services.dart';
import 'package:car_care/features/vehicles/data/firestore_vehicle_repository.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/firebase_options.dart';
import 'package:car_care/shared/files/attachment_picker.dart';
import 'package:car_care/shared/files/file_opener.dart';
import 'package:car_care/shared/location/device_location.dart';
import 'package:car_care/shared/location/geo_point.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide GeoPoint;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/helpers/fake_garage_finder.dart';
import '../test/helpers/fake_notifier.dart';
import '../test/helpers/fake_parking.dart';

const String _host = String.fromEnvironment(
  'AUTH_EMULATOR_HOST',
  defaultValue: '10.0.2.2',
);
const String _projectId = 'carcare-f449a';

/// Ports of the ISOLATED emulator instance (firebase.isolated.json).
const int _authPort = int.fromEnvironment(
  'AUTH_EMULATOR_PORT',
  defaultValue: 9199,
);
const int _firestorePort = int.fromEnvironment(
  'FIRESTORE_EMULATOR_PORT',
  defaultValue: 8180,
);

const GeoPoint _here = GeoPoint(32.0853, 34.7818);

/// About 120 m north of the car: where the user is later.
const GeoPoint _walkedAway = GeoPoint(32.0864, 34.7818);

/// Screenshots for design review (`flutter drive` with
/// test_driver/integration_test.dart and --dart-define=FMC_SCREENSHOTS=true);
/// off in `flutter test`.
const bool _screenshots = bool.fromEnvironment('FMC_SCREENSHOTS');

/// The car's location when parking, then the user's after walking away.
class _WalkingLocation extends FakeDeviceLocation {
  _WalkingLocation() : super(here: _here);

  @override
  Future<LocationFix> currentPrecise({
    Duration timeout = locationReadTimeout,
  }) async {
    final fix = await super.currentPrecise(timeout: timeout);
    here = _walkedAway;
    return fix;
  }
}

const String _password = 'secret123';

/// Emulator REST calls (test setup and checks only).
Future<void> _resetEmulators() async {
  final client = HttpClient();
  try {
    for (final url in [
      'http://$_host:$_authPort/emulator/v1/projects/$_projectId/accounts',
      'http://$_host:$_firestorePort/emulator/v1/projects/$_projectId/databases/(default)/documents',
    ]) {
      final response = await (await client.deleteUrl(Uri.parse(url))).close();
      await response.transform(utf8.decoder).join();
      expect(response.statusCode, 200, reason: url);
    }
  } finally {
    client.close();
  }
}

/// The document's HTTP status read with the emulator's admin access
/// (bypasses the rules; emulator only).
Future<int> _adminStatus(String path) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(
      Uri.parse(
        'http://$_host:$_firestorePort/v1/projects/$_projectId/'
        'databases/(default)/documents/$path',
      ),
    );
    request.headers.set('Authorization', 'Bearer owner');
    final response = await request.close();
    await response.transform(utf8.decoder).join();
    return response.statusCode;
  } finally {
    client.close();
  }
}

Future<void> settle(WidgetTester tester) => tester.pumpAndSettle(
  const Duration(milliseconds: 100),
  EnginePhase.sendSemanticsUpdate,
  const Duration(seconds: 20),
);

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await settle(tester);
  await tester.ensureVisible(finder);
  await settle(tester);
  await tester.tap(finder);
  await settle(tester);
}

/// Waits (up to 20 s) until [condition] holds, pumping frames meanwhile:
/// the server's data reaches the app asynchronously.
Future<void> waitFor(WidgetTester tester, bool Function() condition) async {
  final end = DateTime.now().add(const Duration(seconds: 20));
  while (!condition()) {
    if (DateTime.now().isAfter(end)) fail('timed out');
    await tester.pump(const Duration(milliseconds: 200));
  }
  await settle(tester);
}

Finder _key(String key) => find.byKey(Key(key));

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var surfaceConverted = false;

  /// Saves a screenshot named [name] when [_screenshots] is on. Map tiles
  /// are given a few seconds to load first.
  Future<void> screenshot(WidgetTester tester, String name) async {
    if (!_screenshots) return;
    if (!surfaceConverted) {
      await binding.convertFlutterSurfaceToImage();
      surfaceConverted = true;
    }
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await binding.takeScreenshot(name);
  }

  late FirestoreVehicleRepository vehicles;
  late FirestoreParkingRepository parking;

  setUpAll(() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await FirebaseAuth.instance.useAuthEmulator(_host, _authPort);
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: false,
    );
    FirebaseFirestore.instance.useFirestoreEmulator(_host, _firestorePort);
    vehicles = FirestoreVehicleRepository(fileStore: null);
    parking = FirestoreParkingRepository();
  });

  /// A new account with one active vehicle.
  Future<String> signUpWithVehicle(String email) async {
    final credential = await FirebaseAuth.instance
        .createUserWithEmailAndPassword(email: email, password: _password);
    final uid = credential.user!.uid;
    await vehicles.saveNewVehicle(
      ownerId: uid,
      vehicleId: 'car1',
      details: const VehicleDetails(
        make: 'Toyota',
        model: 'Corolla',
        year: 2020,
        vehicleType: VehicleType.petrol,
      ),
    );
    return uid;
  }

  DocumentReference<Map<String, dynamic>> spotOf(String uid) =>
      FirebaseFirestore.instance.doc('users/$uid/parking/current');

  Future<void> startApp(
    WidgetTester tester, {
    required FakeDeviceLocation location,
    required FakeReminderNotifier notifier,
    required FakeLinkOpener links,
  }) async {
    await tester.pumpWidget(
      CarCareApp(
        authRepository: FirebaseAuthRepository(),
        locale: const Locale('en'),
        garageServices: GarageServices(
          repository: vehicles,
          fileStore: null,
          picker: DeviceAttachmentPicker(),
          maintenance: FirestoreMaintenanceRepository(fileStore: null),
          reminders: FirestoreReminderRepository(),
          fuel: FirestoreFuelRepository(),
          charging: FirestoreChargingRepository(),
          settings: FirestoreUserSettingsRepository(),
          expenses: FirestoreExpenseRepository(),
          fileOpener: DeviceFileOpener(),
          garageFinder: GarageFinderServices(
            directory: AssetGarageDirectorySource(),
            location: location,
            links: links,
          ),
          stationFinder: StationFinderServices(
            directory: AssetStationDirectorySource(),
            location: location,
            links: links,
          ),
          notifications: notifier,
          userRecord: FirestoreUserRecordStore(),
          findMyCar: FindMyCarServices(
            repository: parking,
            markers: FakeParkingReminderMarkers(),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('park, edit with a reminder, walk there and find the car', (
    tester,
  ) async {
    await FirebaseAuth.instance.signOut();
    await _resetEmulators();
    final uid = await signUpWithVehicle('fmc.owner@example.com');
    final notifier = FakeReminderNotifier();
    final links = FakeLinkOpener();
    await startApp(
      tester,
      location: _WalkingLocation(),
      notifier: notifier,
      links: links,
    );

    // FMC-AC-03: saved with the server's time; FMC-SCR-01 opens.
    await waitFor(
      tester,
      () => _key('parking.parkedHere').evaluate().isNotEmpty,
    );
    await screenshot(tester, 'fmc_1_home_button');
    await tapAndSettle(tester, _key('parking.parkedHere'));
    await waitFor(tester, () => _key('parking.details').evaluate().isNotEmpty);
    await waitFor(tester, () => _key('parking.distance').evaluate().isNotEmpty);
    await screenshot(tester, 'fmc_2_details_saved');
    var data = (await spotOf(uid).get()).data()!;
    expect(data['ownerId'], uid);
    expect(data['latitude'], _here.latitude);
    expect(data['longitude'], _here.longitude);
    expect(data['savedAt'], isA<Timestamp>());
    final savedAt = data['savedAt'];
    // FMC-AC-15: the map, both points and the distance.
    expect(_key('parking.markerCar'), findsOneWidget);
    expect(_key('parking.markerYou'), findsOneWidget);
    expect(_key('parking.distance'), findsOneWidget);

    // The pencil opens the note, end time and reminder.
    await tapAndSettle(tester, _key('parking.edit'));
    // FMC-AC-08: the 101st character is not accepted.
    await tester.enterText(_key('parking.editNote'), 'B' * 101);
    await settle(tester);
    expect(
      tester.widget<TextField>(_key('parking.editNote')).controller!.text,
      'B' * 100,
    );
    await tester.enterText(_key('parking.editNote'), 'Level -2, B14');
    // An end time with the 15-minute reminder preselected.
    await tapAndSettle(tester, _key('parking.setEndTime'));
    final material = MaterialLocalizations.of(
      tester.element(find.byType(Dialog)),
    );
    await tapAndSettle(tester, find.text(material.okButtonLabel));
    await tapAndSettle(tester, _key('parking.saveChanges'));
    await waitFor(
      tester,
      () => notifier.scheduled.containsKey(ParkingNotification.id),
    );
    data = (await spotOf(uid).get()).data()!;
    expect(data['note'], 'Level -2, B14');
    expect(data['endTime'], isA<Timestamp>());
    expect(data['reminderMinutes'], 15);
    expect(data['savedAt'], savedAt, reason: 'an edit keeps the time saved');
    expect(
      notifier.scheduled[ParkingNotification.id]!.payload,
      ParkingNotification.payload(uid),
    );
    // The sheet closed once the server confirmed.
    await waitFor(tester, () => _key('parking.form').evaluate().isEmpty);
    await tapAndSettle(tester, _key('parking.edit'));
    await screenshot(tester, 'fmc_3_details_edit');
    Navigator.of(tester.element(_key('parking.form'))).pop();
    await settle(tester);
    await screenshot(tester, 'fmc_4_details_summary');

    // FMC-AC-17: walking directions to the saved point.
    await tapAndSettle(tester, _key('parking.navigate'));
    expect(links.web.single.queryParameters['travelmode'], 'walking');
    expect(
      links.web.single.queryParameters['destination'],
      '${_here.latitude},${_here.longitude}',
    );

    // FMC-AC-13: back on Home the card shows the note.
    await tester.pageBack();
    await settle(tester);
    expect(_key('parking.card'), findsOneWidget);
    expect(find.text('Level -2, B14'), findsOneWidget);
    await screenshot(tester, 'fmc_5_home_card');

    // FMC-AC-19: Found removes it and its reminder; the button returns.
    await tapAndSettle(tester, _key('parking.card'));
    await tapAndSettle(tester, _key('parking.found'));
    await tapAndSettle(tester, _key('parking.foundConfirm'));
    await waitFor(
      tester,
      () => _key('parking.parkedHere').evaluate().isNotEmpty,
    );
    expect((await spotOf(uid).get()).exists, isFalse);
    expect(notifier.scheduled.containsKey(ParkingNotification.id), isFalse);

    await FirebaseAuth.instance.signOut();
    await settle(tester);
  });

  testWidgets('offline: nothing saved or queued; a note-only spot once '
      'online (FMC-AC-16, AC-18)', (tester) async {
    await FirebaseAuth.instance.signOut();
    await _resetEmulators();
    final uid = await signUpWithVehicle('fmc.offline@example.com');
    await startApp(
      tester,
      location: FakeDeviceLocation(accessNow: LocationAccess.deniedForever),
      notifier: FakeReminderNotifier(),
      links: FakeLinkOpener(),
    );
    await waitFor(
      tester,
      () => _key('parking.parkedHere').evaluate().isNotEmpty,
    );
    await tapAndSettle(tester, _key('parking.parkedHere'));
    expect(_key('parking.sheet'), findsOneWidget);
    await tester.enterText(_key('parking.note'), 'Gate 3');

    await FirebaseFirestore.instance.disableNetwork();
    try {
      await tapAndSettle(tester, _key('parking.saveNoteOnly'));
      await waitFor(
        tester,
        () => _key('parking.saveError').evaluate().isNotEmpty,
      );
      expect(find.text('Gate 3'), findsOneWidget, reason: 'kept');
    } finally {
      await FirebaseFirestore.instance.enableNetwork();
    }
    // Nothing was queued to be sent later.
    await tester.pump(const Duration(seconds: 2));
    expect(await _adminStatus('users/$uid/parking/current'), 404);

    await tapAndSettle(tester, _key('parking.saveNoteOnly'));
    await waitFor(tester, () => _key('parking.details').evaluate().isNotEmpty);
    final data = (await spotOf(uid).get()).data()!;
    expect(data['note'], 'Gate 3');
    expect(data['latitude'], isNull);
    expect(_key('parking.navigate'), findsNothing);
    expect(_key('parking.distance'), findsNothing);

    await FirebaseAuth.instance.signOut();
    await settle(tester);
  });

  testWidgets('owner only; vehicles leave the spot; account deletion '
      'removes it (FMC-AC-21, AC-22, AC-24, AC-25)', (tester) async {
    await FirebaseAuth.instance.signOut();
    await _resetEmulators();
    final alice = await signUpWithVehicle('fmc.alice@example.com');
    await parking.saveNewSpot(
      alice,
      ParkingSpot(savedAt: DateTime.now(), location: _here, accuracyMeters: 8),
    );
    final first = (await spotOf(alice).get()).data()!['savedAt'];
    // FMC-AC-21: replaced only once the new one is saved.
    await parking.saveNewSpot(
      alice,
      ParkingSpot(savedAt: DateTime.now(), note: 'Elsewhere'),
    );
    final replaced = (await spotOf(alice).get()).data()!;
    expect(replaced['note'], 'Elsewhere');
    expect(replaced['savedAt'], isNot(first));

    // FMC-AC-25: archiving and deleting the vehicle leave it.
    await vehicles.archiveVehicle(ownerId: alice, vehicleId: 'car1');
    await vehicles.deleteVehicle(ownerId: alice, vehicleId: 'car1');
    expect((await spotOf(alice).get()).exists, isTrue);

    // FMC-AC-22: another account is refused by the server.
    await FirebaseAuth.instance.signOut();
    await FirebaseAuth.instance.createUserWithEmailAndPassword(
      email: 'fmc.bob@example.com',
      password: _password,
    );
    await expectLater(
      spotOf(alice).get(const GetOptions(source: Source.server)),
      throwsA(
        isA<FirebaseException>().having(
          (e) => e.code,
          'code',
          'permission-denied',
        ),
      ),
    );
    await FirebaseAuth.instance.signOut();

    // FMC-AC-24: account deletion removes the spot, before the account.
    await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: 'fmc.alice@example.com',
      password: _password,
    );
    final deletion = AccountDeletionController(
      auth: FirebaseAuthRepository(),
      vehicles: vehicles,
      userRecord: FirestoreUserRecordStore(),
      parking: ParkingAccountCleanup(
        repository: parking,
        markers: FakeParkingReminderMarkers(),
      ),
    );
    expect(
      await deletion.delete(ownerId: alice, password: _password),
      isTrue,
      reason: '${deletion.failure}',
    );
    expect(FirebaseAuth.instance.currentUser, isNull);
    expect(await _adminStatus('users/$alice/parking/current'), 404);
  });
}
