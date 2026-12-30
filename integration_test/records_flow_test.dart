// End-to-end tests of the Maintenance Log, Fuel Log and Expenses against
// LOCAL Firebase emulators, through the app's screens, with the real
// Firestore repositories and the project's security rules
// (firestore.rules, loaded by firebase.isolated.json). No real account or
// production data is touched. File storage is not configured in these
// runs, so attachments are covered by widget tests.
//
// Run against the ISOLATED emulator instance (separate ports; it is
// started and stopped by the command):
//   firebase emulators:exec --config firebase.isolated.json \
//     --project carcare-f449a --only auth,firestore \
//     "flutter test integration_test/records_flow_test.dart -d <android-emulator-id>"
//
// Traceability: MNT-FR-01/05/06/10, FR-036; FUEL-FR-01/03/04/08/10;
// EXP-FR-01/05/06/07/08/09/10.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:car_care/features/account/data/firestore_user_settings_repository.dart';
import 'package:car_care/features/reminders/data/firestore_reminder_repository.dart';
import 'package:car_care/app/app.dart';
import 'package:car_care/features/auth/data/firebase_auth_repository.dart';
import 'package:car_care/features/expenses/data/firestore_expense_repository.dart';
import 'package:car_care/features/expenses/domain/expense.dart';
import 'package:car_care/features/expenses/presentation/expense_messages.dart';
import 'package:car_care/features/fuel/data/firestore_charging_repository.dart';
import 'package:car_care/features/fuel/data/firestore_fuel_repository.dart';
import 'package:car_care/features/garage_finder/application/garage_finder_controller.dart';
import 'package:car_care/features/garage_finder/data/asset_garage_directory_source.dart';
import 'package:car_care/features/maintenance/data/firestore_maintenance_repository.dart';
import 'package:car_care/features/maintenance/domain/maintenance_record.dart';
import 'package:car_care/features/maintenance/presentation/maintenance_messages.dart';
import 'package:car_care/features/station_finder/application/station_finder_controller.dart';
import 'package:car_care/features/station_finder/data/asset_station_directory_source.dart';
import 'package:car_care/features/vehicles/application/garage_services.dart';
import 'package:car_care/features/vehicles/data/firestore_vehicle_repository.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/firebase_options.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/files/attachment_picker.dart';
import 'package:car_care/shared/files/file_opener.dart';
import 'package:car_care/shared/formatting/calendar_date.dart';
import 'package:car_care/shared/links/link_opener.dart';
import 'package:car_care/shared/location/device_location.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/helpers/navigation.dart';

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

Future<void> _settle(WidgetTester tester) => tester.pumpAndSettle(
  const Duration(milliseconds: 100),
  EnginePhase.sendSemanticsUpdate,
  const Duration(seconds: 20),
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await _settle(tester);
  await tester.ensureVisible(finder);
  await _settle(tester);
  await tester.tap(finder);
  await _settle(tester);
}

Future<void> _enter(WidgetTester tester, String key, String text) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.enterText(finder, text);
  await tester.pump();
}

Future<void> _choose(WidgetTester tester, String key, String item) async {
  await _tap(tester, find.byKey(Key(key)));
  await tester.tap(find.text(item).last);
  await _settle(tester);
}

/// Waits (pumping frames) until [finder] matches, for server round trips.
Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  expect(finder, findsWidgets);
}

/// Lets snackbars disappear so they do not cover buttons.
Future<void> _dismissSnackBars(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 10));
  await _settle(tester);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late AppLocalizations l10n;

  setUpAll(() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await FirebaseAuth.instance.useAuthEmulator(_host, _authPort);
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: false,
    );
    FirebaseFirestore.instance.useFirestoreEmulator(_host, _firestorePort);
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  Future<void> startApp(WidgetTester tester) async {
    await tester.pumpWidget(
      CarCareApp(
        authRepository: FirebaseAuthRepository(),
        locale: const Locale('en'),
        garageServices: GarageServices(
          repository: FirestoreVehicleRepository(fileStore: null),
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
    await _settle(tester);
  }

  testWidgets('maintenance, refuels and expenses through the app', (
    tester,
  ) async {
    await FirebaseAuth.instance.signOut();
    await _resetEmulators();
    final uid = (await FirebaseAuth.instance.createUserWithEmailAndPassword(
      email: 'records.owner@example.com',
      password: 'secret123',
    )).user!.uid;
    final vehicles = FirestoreVehicleRepository(fileStore: null);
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
    final vehicleDoc = FirebaseFirestore.instance.doc(
      'users/$uid/vehicles/car1',
    );
    final today = CalendarDate.today();

    await startApp(tester);
    await _waitFor(tester, find.byKey(const Key('dashboard.addFuel')));
    await _waitFor(tester, find.byKey(const Key('expenses.noData')));

    // ---- Maintenance: periodic service with a cost, accept the reminder.
    await openFromNav(tester, 'add.maintenance');
    await _choose(
      tester,
      'maintenanceForm.type',
      l10n.maintenanceTypeLabel(MaintenanceEventType.periodicService),
    );
    await _enter(tester, 'maintenanceForm.odometer', '52000');
    await _enter(tester, 'maintenanceForm.cost', '450.50');
    await _tap(tester, find.byKey(const Key('maintenanceForm.save')));
    await _waitFor(tester, find.byKey(const Key('nextService.dialog')));
    await _tap(tester, find.byKey(const Key('nextService.accept')));
    await _waitFor(tester, find.byKey(const Key('maintenance.reminderSaved')));

    final maintenance = await vehicleDoc.collection('maintenance').get();
    expect(maintenance.docs, hasLength(1));
    final service = maintenance.docs.single.data();
    expect(service['type'], 'periodicService');
    expect(service['costAgorot'], 45050);
    expect(service['source'], 'manual');
    expect(service['date'], CalendarDate.format(today));
    final reminders = await vehicleDoc.collection('reminders').get();
    expect(
      reminders.docs.single.id,
      'nextService_${maintenance.docs.single.id}',
    );
    expect(
      reminders.docs.single.data()['dueDate'],
      CalendarDate.format(CalendarDate.addMonths(today, 6)),
    );
    await _dismissSnackBars(tester);

    // ---- Fuel: two full refuels give a consumption result.
    for (final (liters, amount, odometer) in [
      ('40', '280', '52000'),
      ('30', '210', '52450'),
    ]) {
      await _tap(tester, find.byKey(const Key('dashboard.addFuel')));
      await _enter(tester, 'fuelForm.liters', liters);
      await _enter(tester, 'fuelForm.amount', amount);
      await _enter(tester, 'fuelForm.odometer', odometer);
      await _tap(tester, find.byKey(const Key('fuelForm.save')));
      await _waitFor(tester, find.byKey(const Key('dashboard.addFuel')));
      await _dismissSnackBars(tester);
    }
    final fuel = await vehicleDoc.collection('fuel').get();
    expect(fuel.docs, hasLength(2));
    // FUEL §9.1: every refuel stores its local date and time.
    for (final doc in fuel.docs) {
      expect(doc.data()['date'], CalendarDate.format(today));
      expect(doc.data()['time'], matches(RegExp(r'^\d{2}:\d{2}$')));
    }
    await _waitFor(
      tester,
      find.descendant(
        of: find.byKey(const Key('dashboard.fuel')),
        matching: find.textContaining('15'),
      ),
    );

    // ---- Expense: insurance; the month combines every cost once.
    await openFromNav(tester, 'add.expense');
    await _enter(tester, 'expenseForm.amount', '1200');
    await _choose(
      tester,
      'expenseForm.category',
      l10n.expenseCategoryName(ExpenseCategory.insurance),
    );
    await _tap(tester, find.byKey(const Key('expenseForm.save')));
    await _dismissSnackBars(tester);
    final expenses = await vehicleDoc.collection('expenses').get();
    expect(expenses.docs.single.data()['amountAgorot'], 120000);
    expect(expenses.docs.single.data()['currency'], 'ILS');

    // ₪450.50 + ₪280 + ₪210 + ₪1,200 = ₪2,140.50
    final total = find.descendant(
      of: find.byKey(const Key('dashboard.monthExpenses')),
      matching: find.byKey(const Key('expenses.total')),
    );
    await _waitFor(tester, total);
    await tester.ensureVisible(total);
    expect(tester.widget<Text>(total).data, contains('2,140.50'));

    // ---- Deleting a refuel updates the summary.
    await openFromNav(tester, 'myCar.expenses');
    final fuelEntry = find.byKey(
      Key('expenses.entry.fuel/${fuel.docs.first.id}'),
    );
    await tester.scrollUntilVisible(
      fuelEntry,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await _tap(tester, fuelEntry);
    // Opens the fuel log; delete through the refuel's form.
    await _tap(tester, find.byKey(Key('fuel.record.${fuel.docs.first.id}')));
    await _tap(tester, find.byKey(const Key('fuelForm.delete')));
    await _tap(tester, find.byKey(const Key('confirm.ok')));
    await _settle(tester);
    expect((await vehicleDoc.collection('fuel').get()).docs, hasLength(1));

    // ---- Rules: records of an archived vehicle cannot be created.
    await vehicleDoc.update({
      'status': 'archived',
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await expectLater(
      vehicleDoc.collection('expenses').doc('x').set({
        'ownerId': uid,
        'vehicleId': 'car1',
        'amountAgorot': 100,
        'date': CalendarDate.format(today),
        'category': 'other',
        'note': null,
        'currency': 'ILS',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      throwsA(
        isA<FirebaseException>().having(
          (e) => e.code,
          'code',
          'permission-denied',
        ),
      ),
    );
  });

  // ---------------------------------------------- security review fixes

  Future<String> signUpFresh(String email) async {
    await FirebaseAuth.instance.signOut();
    await _resetEmulators();
    return (await FirebaseAuth.instance.createUserWithEmailAndPassword(
      email: email,
      password: 'secret123',
    )).user!.uid;
  }

  Map<String, Object?> stamps(String uid, String vehicleId) => {
    'ownerId': uid,
    'vehicleId': vehicleId,
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  };

  testWidgets('charging: from the home tariff to the monthly summary', (
    tester,
  ) async {
    final uid = await signUpFresh('charging.owner@example.com');
    await FirestoreVehicleRepository(fileStore: null).saveNewVehicle(
      ownerId: uid,
      vehicleId: 'ev',
      details: const VehicleDetails(
        make: 'Hyundai',
        model: 'Ioniq 5',
        year: 2024,
        vehicleType: VehicleType.electric,
        batteryCapacityKwh: 60,
      ),
    );
    final user = FirebaseFirestore.instance.doc('users/$uid');
    final vehicleDoc = user.collection('vehicles').doc('ev');
    final today = CalendarDate.today();

    await startApp(tester);
    await _waitFor(tester, find.byKey(const Key('dashboard.addCharging')));
    expect(find.byKey(const Key('dashboard.addFuel')), findsNothing);

    // ---- Home charging without a tariff: set it from the form.
    await _tap(tester, find.byKey(const Key('dashboard.addCharging')));
    await _enter(tester, 'chargingForm.energy', '40');
    await _choose(tester, 'chargingForm.location', l10n.chargingLocationHome);
    await _enter(tester, 'chargingForm.odometer', '10000');
    await _enter(tester, 'chargingForm.batteryBefore', '13');
    await _enter(tester, 'chargingForm.batteryAfter', '80');
    await _waitFor(tester, find.byKey(const Key('chargingForm.setTariff')));
    await _tap(tester, find.byKey(const Key('chargingForm.setTariff')));
    await _enter(tester, 'homeTariff.price', '0.6402');
    await _tap(tester, find.byKey(const Key('homeTariff.save')));
    await _waitFor(tester, find.byKey(const Key('chargingForm.homeCostValue')));
    expect((await user.get()).data()!['homeTariffPerKwh'], 6402);
    await _tap(tester, find.byKey(const Key('chargingForm.save')));
    await _waitFor(tester, find.byKey(const Key('dashboard.addCharging')));
    await _dismissSnackBars(tester);

    final first = (await vehicleDoc.collection('charging').get()).docs.single;
    expect(first.data()['amountAgorot'], 2561);
    expect(first.data()['tariffPerKwh'], 6402);
    expect(first.data()['date'], CalendarDate.format(today));
    expect(first.data()['time'], matches(RegExp(r'^\d\d:\d\d$')));

    // ---- Free public charging, 200 km later: 15 kWh/100 km (AC-12).
    await _tap(tester, find.byKey(const Key('dashboard.addCharging')));
    await _enter(tester, 'chargingForm.energy', '30');
    await _choose(tester, 'chargingForm.location', l10n.chargingLocationPublic);
    await _enter(tester, 'chargingForm.amount', '0');
    await _enter(tester, 'chargingForm.odometer', '10200');
    await _enter(tester, 'chargingForm.batteryBefore', '30');
    await _enter(tester, 'chargingForm.batteryAfter', '80');
    await _tap(tester, find.byKey(const Key('chargingForm.save')));
    await _waitFor(
      tester,
      find.descendant(
        of: find.byKey(const Key('dashboard.electric')),
        matching: find.textContaining('15.0'),
      ),
    );
    await _dismissSnackBars(tester);

    // ---- Counted once, as Charging; nothing copied to the expenses.
    final total = find.descendant(
      of: find.byKey(const Key('dashboard.monthExpenses')),
      matching: find.byKey(const Key('expenses.total')),
    );
    await _waitFor(tester, total);
    expect(tester.widget<Text>(total).data, contains('25.61'));
    expect((await vehicleDoc.collection('expenses').get()).docs, isEmpty);

    // ---- A changed tariff leaves the saved cost (AC-21).
    await FirestoreUserSettingsRepository().saveHomeTariff(uid, 9000);
    expect((await first.reference.get()).data()!['amountAgorot'], 2561);

    // ---- Deleting one charge, then the vehicle with the other one.
    await openFromNav(tester, 'myCar.fuel');
    await _tap(tester, find.byKey(Key('charging.record.${first.id}')));
    await _tap(tester, find.byKey(const Key('chargingForm.delete')));
    await _tap(tester, find.byKey(const Key('confirm.ok')));
    await _settle(tester);
    expect((await vehicleDoc.collection('charging').get()).docs, hasLength(1));
    await FirestoreVehicleRepository(fileStore: null)
        .deleteVehicle(ownerId: uid, vehicleId: 'ev');
    expect((await vehicleDoc.collection('charging').get()).docs, isEmpty);
    expect((await user.get()).data()!['homeTariffPerKwh'], 9000);

    // ---- Removing the tariff.
    await FirestoreUserSettingsRepository().saveHomeTariff(uid, null);
    expect(await FirestoreUserSettingsRepository().fetchHomeTariff(uid), null);
  });

  testWidgets('permanent deletion removes more than 400 records per '
      'collection with the real deletion code and rules', (tester) async {
    final uid = await signUpFresh('bulk.owner@example.com');
    final vehicles = FirestoreVehicleRepository(fileStore: null);
    await vehicles.saveNewVehicle(
      ownerId: uid,
      vehicleId: 'bulk',
      details: const VehicleDetails(
        make: 'Toyota',
        model: 'Yaris',
        year: 2019,
        vehicleType: VehicleType.plugInHybrid,
        powertrain: Powertrain.electricPetrol,
      ),
    );
    final vehicle = FirebaseFirestore.instance.doc('users/$uid/vehicles/bulk');
    const perCollection = 450; // more than one 400-document batch
    const reminders = 30;

    // Created by the owner through the rules (active vehicle).
    for (final (collection, fields) in [
      (
        'maintenance',
        {
          'type': 'periodicService',
          'date': '2026-11-02',
          'odometerKm': null,
          'description': null,
          'costAgorot': 100,
          'source': 'manual',
          'attachmentPath': null,
          'attachmentType': null,
          'attachmentSize': null,
          'attachmentName': null,
        },
      ),
      (
        'fuel',
        {
          'date': '2026-11-02',
          'time': '08:15',
          'liters': 40.0,
          'amountAgorot': 28000,
          'odometerKm': 52000,
          'fullTank': true,
          'odometerDecreaseConfirmed': false,
        },
      ),
      (
        'charging',
        {
          'date': '2026-11-02',
          'time': '08:15',
          'energyKwh': 40.0,
          'location': 'publicStation',
          'amountAgorot': 6000,
          'tariffPerKwh': null,
          'odometerKm': 52000,
          'batteryBefore': 20,
          'batteryAfter': 80,
          'odometerDecreaseConfirmed': false,
        },
      ),
      (
        'expenses',
        {
          'amountAgorot': 100,
          'date': '2026-11-02',
          'category': 'other',
          'note': null,
          'currency': 'ILS',
        },
      ),
    ]) {
      for (var start = 0; start < perCollection; start += 225) {
        final batch = FirebaseFirestore.instance.batch();
        for (var i = start; i < start + 225; i++) {
          batch.set(vehicle.collection(collection).doc('r$i'), {
            ...fields,
            ...stamps(uid, 'bulk'),
          });
        }
        await batch.commit();
      }
    }
    // Reminders look up their maintenance record: small batches.
    for (var start = 0; start < reminders; start += 9) {
      final batch = FirebaseFirestore.instance.batch();
      for (var i = start; i < min(start + 9, reminders); i++) {
        batch.set(vehicle.collection('reminders').doc('nextService_r$i'), {
          'type': 'nextService',
          'dueDate': '2027-05-02',
          'status': 'active',
          'sourceType': 'maintenance',
          'sourceId': 'r$i',
          ...stamps(uid, 'bulk'),
        });
      }
      await batch.commit();
    }
    for (final c in ['maintenance', 'fuel', 'charging', 'expenses']) {
      expect((await vehicle.collection(c).count().get()).count, perCollection);
    }

    // Archived vehicles are deleted permanently through the same flow.
    await vehicles.archiveVehicle(ownerId: uid, vehicleId: 'bulk');
    await vehicles.deleteVehicle(ownerId: uid, vehicleId: 'bulk');

    for (final c in [
      'maintenance',
      'reminders',
      'fuel',
      'charging',
      'expenses',
    ]) {
      expect((await vehicle.collection(c).count().get()).count, 0, reason: c);
    }
    expect((await vehicle.get()).exists, isFalse);
  });

  testWidgets('a periodic service and its reminder are removed together; '
      'archived records stay', (tester) async {
    final uid = await signUpFresh('reminder.owner@example.com');
    final vehicles = FirestoreVehicleRepository(fileStore: null);
    await vehicles.saveNewVehicle(
      ownerId: uid,
      vehicleId: 'car',
      details: const VehicleDetails(
        make: 'Kia',
        model: 'Picanto',
        year: 2021,
        vehicleType: VehicleType.petrol,
      ),
    );
    final maintenance = FirestoreMaintenanceRepository(fileStore: null);
    final reminderRepo = FirestoreReminderRepository();
    final vehicle = FirebaseFirestore.instance.doc('users/$uid/vehicles/car');
    final date = CalendarDate.today().subtract(const Duration(days: 1));
    MaintenanceDetails details(MaintenanceEventType type) =>
        MaintenanceDetails(type: type, date: date);

    Future<void> service(String id, MaintenanceEventType type) async {
      await maintenance.saveRecord(
        ownerId: uid,
        vehicleId: 'car',
        recordId: id,
        isNew: true,
        details: details(type),
        attachment: null,
      );
    }

    Future<void> remind(String id) => reminderRepo.saveNextServiceReminder(
      ownerId: uid,
      vehicleId: 'car',
      recordId: id,
      dueDate: CalendarDate.addMonths(date, 6),
    );

    Future<bool> reminderExists(String id) async =>
        (await vehicle.collection('reminders').doc('nextService_$id').get())
            .exists;

    await service('m1', MaintenanceEventType.periodicService);
    await service('m2', MaintenanceEventType.periodicService);
    await service('r1', MaintenanceEventType.repair);
    await remind('m1');
    await remind('m2');
    // A reminder needs an existing periodic service.
    await expectLater(remind('r1'), throwsA(isA<DataException>()));
    await expectLater(remind('missing'), throwsA(isA<DataException>()));

    await maintenance.deleteRecord(
      ownerId: uid,
      vehicleId: 'car',
      recordId: 'm1',
    );
    expect(await reminderExists('m1'), isFalse);

    await maintenance.saveRecord(
      ownerId: uid,
      vehicleId: 'car',
      recordId: 'm2',
      isNew: false,
      details: details(MaintenanceEventType.repair),
      attachment: null,
    );
    expect(await reminderExists('m2'), isFalse);

    // Archived: readable, not deletable (app and rules).
    await vehicles.archiveVehicle(ownerId: uid, vehicleId: 'car');
    await expectLater(
      maintenance.deleteRecord(ownerId: uid, vehicleId: 'car', recordId: 'r1'),
      throwsA(isA<DataException>()),
    );
    await expectLater(
      vehicle.collection('maintenance').doc('r1').delete(),
      throwsA(
        isA<FirebaseException>().having(
          (e) => e.code,
          'code',
          'permission-denied',
        ),
      ),
    );
    expect(
      (await vehicle.collection('maintenance').doc('r1').get()).exists,
      isTrue,
    );
  });
}
