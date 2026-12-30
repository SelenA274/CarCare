// End-to-end tests of F1 My Garage against LOCAL Firebase emulators.
// No real account or production data is
// touched. File storage is not configured in these runs (Supabase is not
// part of the local setup), so images are covered by unit/widget tests.
//
// Run against the ISOLATED emulator instance (separate ports; it is
// started and stopped by the command, and the manual-testing emulator on
// 9099/8080 is never touched). Note: `flutter test integration_test`
// installs the app on the device, replacing an installed copy, and
// uninstalls it afterwards.
//   firebase emulators:exec --config firebase.isolated.json \
//     --project carcare-f449a --only auth,firestore \
//     "flutter test integration_test -d <android-emulator-id>"
//
// Traceability: GAR-AC-01, AC-02, AC-07, AC-08, AC-09, AC-10 (no queued
// write offline), AC-11 (new session), AC-12.
import 'dart:convert';
import 'dart:io';

import 'package:car_care/features/account/data/firestore_user_settings_repository.dart';
import 'package:car_care/features/account/application/account_deletion.dart';
import 'package:car_care/features/account/data/firestore_user_record_store.dart';
import 'package:car_care/features/reminders/data/firestore_reminder_repository.dart';
import 'package:car_care/app/app.dart';
import 'package:car_care/features/expenses/data/firestore_expense_repository.dart';
import 'package:car_care/features/fuel/data/firestore_charging_repository.dart';
import 'package:car_care/features/fuel/data/firestore_fuel_repository.dart';
import 'package:car_care/features/fuel/domain/charging_record.dart';
import 'package:car_care/features/maintenance/data/firestore_maintenance_repository.dart';
import 'package:car_care/shared/files/file_opener.dart';
import 'package:car_care/features/auth/data/firebase_auth_repository.dart';
import 'package:car_care/features/garage_finder/application/garage_finder_controller.dart';
import 'package:car_care/features/garage_finder/data/asset_garage_directory_source.dart';
import 'package:car_care/features/station_finder/application/station_finder_controller.dart';
import 'package:car_care/features/station_finder/data/asset_station_directory_source.dart';
import 'package:car_care/features/vehicles/application/garage_services.dart';
import 'package:car_care/features/vehicles/data/firestore_vehicle_repository.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/files/attachment_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:car_care/firebase_options.dart';
import 'package:car_care/shared/links/link_opener.dart';
import 'package:car_care/shared/location/device_location.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/helpers/navigation.dart';

const String _host = String.fromEnvironment(
  'AUTH_EMULATOR_HOST',
  defaultValue: '10.0.2.2',
);
const String _projectId = 'carcare-f449a';

/// Ports of the ISOLATED emulator instance (firebase.isolated.json). These
/// tests delete all emulator accounts and data, so they never use the
/// emulator for manual testing (9099/8080).
const int _authPort = int.fromEnvironment(
  'AUTH_EMULATOR_PORT',
  defaultValue: 9199,
);
const int _firestorePort = int.fromEnvironment(
  'FIRESTORE_EMULATOR_PORT',
  defaultValue: 8180,
);

/// Emulator REST calls (test setup only).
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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late FirestoreVehicleRepository repository;

  setUpAll(() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await FirebaseAuth.instance.useAuthEmulator(_host, _authPort);
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: false,
    );
    FirebaseFirestore.instance.useFirestoreEmulator(_host, _firestorePort);
    repository = FirestoreVehicleRepository(fileStore: null);
  });

  Future<String> signUp(String email) async {
    final credential = await FirebaseAuth.instance
        .createUserWithEmailAndPassword(email: email, password: 'secret123');
    return credential.user!.uid;
  }

  Future<void> startApp(WidgetTester tester) async {
    await tester.pumpWidget(
      CarCareApp(
        authRepository: FirebaseAuthRepository(),
        garageServices: GarageServices(
          repository: repository,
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
            location: const GeolocatorDeviceLocation(),
            links: const DeviceLinkOpener(),
          ),
          stationFinder: StationFinderServices(
            directory: AssetStationDirectorySource(),
            location: const GeolocatorDeviceLocation(),
            links: const DeviceLinkOpener(),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  /// Chooses [value] in the dropdown [key] of SCR-04.
  Future<void> choose<T>(WidgetTester tester, String key, T value) async {
    await tapAndSettle(tester, find.byKey(Key(key)));
    await tester.tap(
      find
          .byWidgetPredicate(
            (w) => w is DropdownMenuItem<T> && w.value == value,
          )
          .last,
      // The tap lands on the menu row around the item; the saved values are
      // checked by the test.
      warnIfMissed: false,
    );
    await settle(tester);
  }

  CollectionReference<Map<String, dynamic>> vehiclesOf(String uid) =>
      FirebaseFirestore.instance.collection('users/$uid/vehicles');

  testWidgets('add, edit, archive and delete a vehicle through the app', (
    tester,
  ) async {
    await FirebaseAuth.instance.signOut();
    await _resetEmulators();
    final uid = await signUp('garage.owner@example.com');
    await startApp(tester);

    // AC-01: empty state.
    expect(find.byKey(const Key('dashboard.emptyState')), findsOneWidget);

    // AC-02: add with the required fields only.
    await tapAndSettle(tester, find.byKey(const Key('noVehicle.add')));
    await tester.enterText(find.byKey(const Key('vehicleForm.make')), 'Toyota');
    await tester.enterText(
      find.byKey(const Key('vehicleForm.model')),
      'Corolla',
    );
    await tester.enterText(find.byKey(const Key('vehicleForm.year')), '2020');
    await choose(tester, 'vehicleForm.type', VehicleType.petrol);
    await tester.enterText(
      find.byKey(const Key('vehicleForm.odometer')),
      '54000',
    );
    await tapAndSettle(tester, find.byKey(const Key('vehicleForm.save')));
    expect(find.text('Toyota Corolla'), findsOneWidget);

    var docs = (await vehiclesOf(uid).get()).docs;
    expect(docs, hasLength(1));
    final id = docs.single.id;
    final data = docs.single.data();
    expect(data['ownerId'], uid);
    expect(data['status'], 'active');
    expect(data['odometerKm'], 54000);
    expect(data['fuelType'], 'petrol');
    expect(data['powertrain'], isNull);
    expect(data['createdAt'], isA<Timestamp>());

    // AC-12: edit keeps the same vehicle.
    await openFromNav(tester, 'myCar.details');
    await tapAndSettle(tester, find.byKey(const Key('vehicleDetails.menu')));
    await tapAndSettle(tester, find.byKey(const Key('vehicleMenu.edit')));
    await tester.enterText(find.byKey(const Key('vehicleForm.model')), 'Yaris');
    // GAR-FR-13: a plug-in hybrid also needs its powertrain.
    await choose(tester, 'vehicleForm.type', VehicleType.plugInHybrid);
    await choose(tester, 'vehicleForm.powertrain', Powertrain.electricPetrol);
    await tapAndSettle(tester, find.byKey(const Key('vehicleForm.save')));
    expect(find.text('Toyota Yaris'), findsWidgets);
    docs = (await vehiclesOf(uid).get()).docs;
    expect(docs, hasLength(1));
    expect(docs.single.id, id);
    expect(docs.single.data()['model'], 'Yaris');
    expect(docs.single.data()['fuelType'], 'plugInHybrid');
    expect(docs.single.data()['powertrain'], 'electricPetrol');

    // AC-07: archive.
    await tapAndSettle(tester, find.byKey(const Key('vehicleDetails.menu')));
    await tapAndSettle(tester, find.byKey(const Key('vehicleMenu.archive')));
    await tapAndSettle(tester, find.byKey(const Key('archive.confirm')));
    expect(
      find.byKey(const Key('vehicleDetails.archivedNotice')),
      findsOneWidget,
    );
    expect((await vehiclesOf(uid).doc(id).get()).data()!['status'], 'archived');

    // AC-08: permanent deletion after confirmation.
    await tapAndSettle(tester, find.byKey(const Key('vehicleDetails.menu')));
    await tapAndSettle(tester, find.byKey(const Key('vehicleMenu.delete')));
    await tapAndSettle(tester, find.byKey(const Key('delete.confirm')));
    expect(find.byKey(const Key('delete.done')), findsOneWidget);
    expect((await vehiclesOf(uid).get()).docs, isEmpty);
    // The details were opened from My car.
    expect(find.byKey(const Key('myCar.emptyState')), findsOneWidget);

    await FirebaseAuth.instance.signOut();
    await settle(tester);
  });

  testWidgets('AC-11: a saved vehicle appears in a new session; AC-09: '
      'another account cannot read it', (tester) async {
    await FirebaseAuth.instance.signOut();
    await _resetEmulators();
    final owner = await signUp('owner@example.com');
    await repository.saveNewVehicle(
      ownerId: owner,
      vehicleId: repository.newVehicleId(owner),
      details: const VehicleDetails(
        make: 'Kia',
        model: 'Niro',
        year: 2022,
        vehicleType: VehicleType.petrol,
      ),
    );
    await FirebaseAuth.instance.signOut();

    // New session of the same account (stands in for "device B").
    await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: 'owner@example.com',
      password: 'secret123',
    );
    await startApp(tester);
    expect(find.text('Kia Niro'), findsOneWidget);
    await FirebaseAuth.instance.signOut();
    await settle(tester);

    await signUp('intruder@example.com');
    await expectLater(
      vehiclesOf(owner).get(),
      throwsA(
        isA<FirebaseException>().having(
          (e) => e.code,
          'code',
          'permission-denied',
        ),
      ),
    );
    await expectLater(
      repository.watchVehicles(owner).first,
      throwsA(
        isA<DataException>().having(
          (e) => e.failure,
          'failure',
          DataFailure.permissionDenied,
        ),
      ),
    );
    await FirebaseAuth.instance.signOut();
  });

  testWidgets('AC-10: offline, a save fails and nothing is queued for later', (
    tester,
  ) async {
    await FirebaseAuth.instance.signOut();
    await _resetEmulators();
    final uid = await signUp('offline@example.com');
    final vehicleId = repository.newVehicleId(uid);

    await FirebaseFirestore.instance.disableNetwork();
    final stopwatch = Stopwatch()..start();
    await expectLater(
      repository.saveNewVehicle(
        ownerId: uid,
        vehicleId: vehicleId,
        details: const VehicleDetails(
          make: 'Seat',
          model: 'Ibiza',
          year: 2018,
          vehicleType: VehicleType.petrol,
        ),
      ),
      throwsA(
        isA<DataException>().having(
          (e) => e.failure,
          'failure',
          DataFailure.network,
        ),
      ),
    );
    stopwatch.stop();
    // Reported within the 15 s client limit (GAR-NFR-07, PROPOSED target).
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 17)));

    await FirebaseFirestore.instance.enableNetwork();
    // Give a queued write (if there were one) time to reach the server.
    await Future<void>.delayed(const Duration(seconds: 3));
    final doc = await vehiclesOf(uid).doc(vehicleId).get();
    expect(doc.exists, isFalse, reason: 'an offline save must not be queued');

    // Retry with the same id succeeds once online, and creates one vehicle.
    await repository.saveNewVehicle(
      ownerId: uid,
      vehicleId: vehicleId,
      details: const VehicleDetails(
        make: 'Seat',
        model: 'Ibiza',
        year: 2018,
        vehicleType: VehicleType.petrol,
      ),
    );
    await repository.saveNewVehicle(
      ownerId: uid,
      vehicleId: vehicleId,
      details: const VehicleDetails(
        make: 'Seat',
        model: 'Leon',
        year: 2018,
        vehicleType: VehicleType.petrol,
      ),
    );
    final docs = (await vehiclesOf(uid).get()).docs;
    expect(docs, hasLength(1));
    expect(docs.single.data()['model'], 'Leon');
    await FirebaseAuth.instance.signOut();
  });

  testWidgets('an interrupted deletion is resumed and completed', (
    tester,
  ) async {
    await FirebaseAuth.instance.signOut();
    await _resetEmulators();
    final uid = await signUp('resume@example.com');
    final vehicleId = repository.newVehicleId(uid);
    await repository.saveNewVehicle(
      ownerId: uid,
      vehicleId: vehicleId,
      details: const VehicleDetails(
        make: 'Fiat',
        model: '500',
        year: 2015,
        vehicleType: VehicleType.petrol,
      ),
    );
    // Simulate a deletion that stopped right after marking.
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final ref = vehiclesOf(uid).doc(vehicleId);
      await tx.get(ref);
      tx.update(ref, {
        'status': 'deleted',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    await startApp(tester);
    expect(find.byKey(const Key('dashboard.emptyState')), findsOneWidget);
    for (var i = 0; i < 20; i++) {
      if (!(await vehiclesOf(uid).doc(vehicleId).get()).exists) break;
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect((await vehiclesOf(uid).doc(vehicleId).get()).exists, isFalse);
    await FirebaseAuth.instance.signOut();
    await settle(tester);
  });

  testWidgets('FR-005: account deletion removes the consent, the tariff, every '
      'vehicle (also archived or marked as deleted) with its charges, and the '
      'account', (tester) async {
    await FirebaseAuth.instance.signOut();
    await _resetEmulators();
    final uid = await signUp('delete-account@example.com');
    final userDoc = FirebaseFirestore.instance.doc('users/$uid');
    await userDoc.set({
      'invoiceAiConsent': true,
      'invoiceAiConsentAt': FieldValue.serverTimestamp(),
    });
    await FirestoreUserSettingsRepository().saveHomeTariff(uid, 6402);
    const details = VehicleDetails(
      make: 'Kia',
      model: 'EV6',
      year: 2021,
      vehicleType: VehicleType.electric,
    );
    final ids = [for (var i = 0; i < 3; i++) repository.newVehicleId(uid)];
    for (final id in ids) {
      await repository.saveNewVehicle(
        ownerId: uid,
        vehicleId: id,
        details: details,
      );
      await FirestoreChargingRepository().saveRecord(
        ownerId: uid,
        vehicleId: id,
        recordId: 'c1',
        isNew: true,
        details: ChargingDetails(
          chargedAt: DateTime(2026, 11, 2, 7, 45),
          energyKwh: 40,
          location: ChargingLocation.home,
          amountAgorot: 2561,
          tariffPerKwh: 6402,
          odometerKm: 1000,
          batteryBefore: 20,
          batteryAfter: 80,
        ),
      );
    }
    await repository.archiveVehicle(ownerId: uid, vehicleId: ids[1]);
    // An earlier deletion that stopped right after marking.
    await vehiclesOf(uid).doc(ids[2]).update({
      'status': 'deleted',
      'updatedAt': FieldValue.serverTimestamp(),
    });

    // fetchVehicles reads every vehicle from the server, in every state.
    final fetched = await repository.fetchVehicles(uid);
    expect(fetched.map((v) => v.id).toSet(), ids.toSet());

    final deletion = AccountDeletionController(
      auth: FirebaseAuthRepository(),
      vehicles: repository,
      userRecord: FirestoreUserRecordStore(),
    );
    expect(
      await deletion.delete(ownerId: uid, password: 'secret123'),
      isTrue,
      reason: '${deletion.failure}',
    );
    expect(FirebaseAuth.instance.currentUser, isNull);

    // The account is gone, so read the data with the emulator's admin
    // access (bypasses the rules; emulator only).
    final client = HttpClient();
    try {
      for (final path in [
        'users/$uid',
        'users/$uid/vehicles',
        for (final id in ids) 'users/$uid/vehicles/$id/charging',
      ]) {
        final request = await client.getUrl(
          Uri.parse(
            'http://$_host:$_firestorePort/v1/projects/$_projectId/'
            'databases/(default)/documents/$path',
          ),
        );
        request.headers.set('Authorization', 'Bearer owner');
        final response = await request.close();
        final body = await response.transform(utf8.decoder).join();
        if (path != 'users/$uid') {
          expect(response.statusCode, 200, reason: body);
          expect(body.contains('"documents"'), isFalse, reason: body);
        } else {
          expect(response.statusCode, 404, reason: body);
        }
      }
    } finally {
      client.close();
    }
    await expectLater(
      FirebaseAuth.instance.signInWithEmailAndPassword(
        email: 'delete-account@example.com',
        password: 'secret123',
      ),
      throwsA(isA<FirebaseAuthException>()),
    );
  });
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
