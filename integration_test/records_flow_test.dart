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
//     "flutter test integration_test/records_flow_test.dart --flavor prod -d <android-emulator-id>"
//
// Traceability: MNT-FR-01/05/06/10, FR-036; FUEL-FR-01/03/04/08/10;
// EXP-FR-01/05/06/07/08/09/10.
import 'dart:convert';
import 'dart:io';

import 'package:car_care/app/app.dart';
import 'package:car_care/features/auth/data/firebase_auth_repository.dart';
import 'package:car_care/features/expenses/data/firestore_expense_repository.dart';
import 'package:car_care/features/expenses/domain/expense.dart';
import 'package:car_care/features/expenses/presentation/expense_messages.dart';
import 'package:car_care/features/fuel/data/firestore_fuel_repository.dart';
import 'package:car_care/features/maintenance/data/firestore_maintenance_repository.dart';
import 'package:car_care/features/maintenance/domain/maintenance_record.dart';
import 'package:car_care/features/maintenance/presentation/maintenance_messages.dart';
import 'package:car_care/features/vehicles/application/garage_services.dart';
import 'package:car_care/features/vehicles/data/firestore_vehicle_repository.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/firebase_options.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:car_care/shared/files/attachment_picker.dart';
import 'package:car_care/shared/files/file_opener.dart';
import 'package:car_care/shared/formatting/calendar_date.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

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
          reminders: FirestoreNextServiceReminderRepository(),
          fuel: FirestoreFuelRepository(),
          expenses: FirestoreExpenseRepository(),
          fileOpener: DeviceFileOpener(),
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
      ),
    );
    final vehicleDoc = FirebaseFirestore.instance.doc(
      'users/$uid/vehicles/car1',
    );
    final today = CalendarDate.today();

    await startApp(tester);
    await _waitFor(tester, find.byKey(const Key('dashboard.addMaintenance')));
    await _waitFor(tester, find.byKey(const Key('expenses.noData')));

    // ---- Maintenance: periodic service with a cost, accept the reminder.
    await _tap(tester, find.byKey(const Key('dashboard.addMaintenance')));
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
    await _waitFor(
      tester,
      find.descendant(
        of: find.byKey(const Key('dashboard.fuel')),
        matching: find.textContaining('15'),
      ),
    );

    // ---- Expense: insurance; the month combines every cost once.
    await _tap(tester, find.byKey(const Key('dashboard.addExpense')));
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
    await _tap(tester, find.byKey(const Key('dashboard.viewExpenses')));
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
}
