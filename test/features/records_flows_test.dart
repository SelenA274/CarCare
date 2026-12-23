// The Maintenance Log, Fuel Log and Expenses flows through the real
// screens, backed by in-memory repositories (no Firebase, no network).
// Traceability: MNT-FR-01/02/05/06/07, FR-036; FUEL-FR-01/02/03/04/06/08;
// EXP-FR-01/03/05/06/07/08/09.
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/features/expenses/domain/expense.dart';
import 'package:car_care/features/expenses/presentation/expense_messages.dart';
import 'package:car_care/features/fuel/domain/fuel_record.dart';
import 'package:car_care/features/maintenance/domain/maintenance_record.dart';
import 'package:car_care/features/maintenance/domain/maintenance_validators.dart';
import 'package:car_care/features/maintenance/presentation/maintenance_messages.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/files/attachment.dart';
import 'package:car_care/shared/formatting/calendar_date.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/fake_files.dart';
import '../helpers/fake_record_repositories.dart';
import '../helpers/fake_vehicle_repository.dart';
import '../helpers/pump_app.dart';

const _en = Locale('en');

class _Harness {
  _Harness({VehicleType type = VehicleType.petrol, Powertrain? powertrain})
    : vehicles = FakeVehicleRepository(
        initial: [
          testVehicle(
            id: 'v1',
            vehicleType: type,
            powertrain: powertrain,
            createdAt: DateTime(2025),
          ),
        ],
      );

  final auth = FakeAuthRepository(initialUser: const AuthUser(uid: 'u1'));
  final FakeVehicleRepository vehicles;
  final reminders = FakeReminderRepository();
  late final maintenance = FakeMaintenanceRepository(reminders: reminders);
  final fuel = FakeFuelRepository();
  final expenses = FakeExpenseRepository();
  final fileStore = FakeFileStore();
  final picker = FakeAttachmentPicker();
  late AppLocalizations l10n;

  Future<void> start(WidgetTester tester, {bool withFiles = true}) async {
    addTearDown(auth.dispose);
    addTearDown(vehicles.dispose);
    l10n = await l10nFor(_en);
    await pumpCarCareApp(
      tester,
      repository: auth,
      locale: _en,
      size: PhoneSizes.large,
      garageServices: fakeGarageServices(
        vehicles: vehicles,
        fileStore: fileStore,
        withFileStore: withFiles,
        picker: picker,
        maintenance: maintenance,
        reminders: reminders,
        fuel: fuel,
        expenses: expenses,
      ),
    );
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _dismissSnackBars(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 10));
  await tester.pumpAndSettle();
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
  await tester.pumpAndSettle();
}

Future<void> _addRefuel(
  WidgetTester tester, {
  required String liters,
  required String amount,
  required String odometer,
}) async {
  await _tap(tester, find.byKey(const Key('dashboard.addFuel')));
  await _enter(tester, 'fuelForm.liters', liters);
  await _enter(tester, 'fuelForm.amount', amount);
  await _enter(tester, 'fuelForm.odometer', odometer);
  await _tap(tester, find.byKey(const Key('fuelForm.save')));
}

void main() {
  final today = CalendarDate.today();

  group('Maintenance Log', () {
    testWidgets('add a periodic service and accept the next-service '
        'reminder', (tester) async {
      final h = _Harness();
      await h.start(tester);

      await _tap(tester, find.byKey(const Key('dashboard.addMaintenance')));
      // Type is required (MNT-FR-02).
      await _tap(tester, find.byKey(const Key('maintenanceForm.save')));
      expect(h.maintenance.table.saveCalls, 0);
      expect(
        find.text(
          h.l10n.maintenanceFieldErrorMessage(
            MaintenanceFieldError.typeRequired,
          ),
        ),
        findsOneWidget,
      );

      await _choose(
        tester,
        'maintenanceForm.type',
        h.l10n.maintenanceTypeLabel(MaintenanceEventType.periodicService),
      );
      await _enter(tester, 'maintenanceForm.odometer', '52000');
      await _enter(tester, 'maintenanceForm.cost', '450.50');
      await _enter(tester, 'maintenanceForm.description', 'Oil and filters');
      await _tap(tester, find.byKey(const Key('maintenanceForm.save')));

      final saved = h.maintenance.records('u1', 'v1').single;
      expect(saved.details.type, MaintenanceEventType.periodicService);
      expect(saved.details.date, today);
      expect(saved.details.odometerKm, 52000);
      expect(saved.details.costAgorot, 45050);
      expect(saved.source, MaintenanceSource.manual);

      // FR-036: the suggestion appears; nothing is created before accepting.
      expect(find.byKey(const Key('nextService.dialog')), findsOneWidget);
      expect(h.reminders.calls, 0);
      await _tap(tester, find.byKey(const Key('nextService.accept')));
      final reminder = h.reminders.reminders[saved.id]!;
      expect(reminder.dueDate, CalendarDate.addMonths(today, 6));
      expect(reminder.vehicleId, 'v1');

      // The cost is part of this month's expenses on the dashboard.
      final summary = find.byKey(const Key('dashboard.monthExpenses'));
      await tester.ensureVisible(summary);
      expect(
        find.descendant(
          of: summary,
          matching: find.byKey(const Key('expenses.category.maintenance')),
        ),
        findsOneWidget,
      );

      // History, details, edit and delete (MNT-FR-05/06).
      expect(
        find.byKey(const Key('maintenance.reminderSaved')),
        findsOneWidget,
      );
      await _dismissSnackBars(tester);
      await _tap(tester, find.byKey(const Key('dashboard.openMaintenance')));
      expect(find.byKey(Key('maintenance.record.${saved.id}')), findsOneWidget);
      await _tap(tester, find.byKey(Key('maintenance.record.${saved.id}')));
      expect(find.text('Oil and filters'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('maintenance.edit')));
      await _enter(tester, 'maintenanceForm.cost', '500');
      await _tap(tester, find.byKey(const Key('maintenanceForm.save')));
      expect(
        h.maintenance.records('u1', 'v1').single.details.costAgorot,
        50000,
      );
      expect(h.maintenance.records('u1', 'v1'), hasLength(1));
      // An edit does not offer a second reminder.
      expect(find.byKey(const Key('nextService.dialog')), findsNothing);

      await _tap(tester, find.byKey(const Key('maintenance.delete')));
      expect(find.byKey(const Key('maintenance.deleteDialog')), findsOneWidget);
      await _tap(tester, find.byKey(const Key('confirm.ok')));
      expect(h.maintenance.records('u1', 'v1'), isEmpty);
      expect(find.byKey(const Key('maintenance.empty')), findsOneWidget);
    });

    testWidgets('a description too long for the server is caught', (
      tester,
    ) async {
      final h = _Harness();
      await h.start(tester);
      await _tap(tester, find.byKey(const Key('dashboard.addMaintenance')));
      await _choose(
        tester,
        'maintenanceForm.type',
        h.l10n.maintenanceTypeLabel(MaintenanceEventType.repair),
      );
      await _enter(
        tester,
        'maintenanceForm.description',
        'ع' * 499 + '\u{1F600}', // Arabic + emoji: 501 as stored
      );
      await tester.pumpAndSettle();
      expect(find.text(h.l10n.recordTextTooLong(500)), findsOneWidget);
      await _tap(tester, find.byKey(const Key('maintenanceForm.save')));
      expect(h.maintenance.table.saveCalls, 0);
    });

    testWidgets('the reminder goes when its service is deleted or is no '
        'longer periodic', (tester) async {
      final h = _Harness();
      final date = today.subtract(const Duration(days: 1));
      for (final id in ['m1', 'm2']) {
        h.maintenance.seed(
          'u1',
          MaintenanceRecord(
            id: id,
            vehicleId: 'v1',
            details: MaintenanceDetails(
              type: MaintenanceEventType.periodicService,
              date: date,
            ),
          ),
        );
        await h.reminders.saveNextServiceReminder(
          ownerId: 'u1',
          vehicleId: 'v1',
          recordId: id,
          dueDate: CalendarDate.addMonths(date, 6),
        );
      }
      await h.start(tester);
      await _tap(tester, find.byKey(const Key('dashboard.openMaintenance')));

      // Delete m1.
      await _tap(tester, find.byKey(const Key('maintenance.record.m1')));
      await _tap(tester, find.byKey(const Key('maintenance.delete')));
      await _tap(tester, find.byKey(const Key('confirm.ok')));
      expect(h.reminders.reminders.keys, ['m2']);

      // Change m2 to a repair.
      await _tap(tester, find.byKey(const Key('maintenance.record.m2')));
      await _tap(tester, find.byKey(const Key('maintenance.edit')));
      await _choose(
        tester,
        'maintenanceForm.type',
        h.l10n.maintenanceTypeLabel(MaintenanceEventType.repair),
      );
      await _tap(tester, find.byKey(const Key('maintenanceForm.save')));
      expect(
        h.maintenance.records('u1', 'v1').single.details.type,
        MaintenanceEventType.repair,
      );
      expect(h.reminders.reminders, isEmpty);
    });

    testWidgets('a repair offers no reminder', (tester) async {
      final h = _Harness();
      await h.start(tester);
      await _tap(tester, find.byKey(const Key('dashboard.addMaintenance')));
      await _choose(
        tester,
        'maintenanceForm.type',
        h.l10n.maintenanceTypeLabel(MaintenanceEventType.repair),
      );
      await _tap(tester, find.byKey(const Key('maintenanceForm.save')));
      expect(h.maintenance.records('u1', 'v1'), hasLength(1));
      expect(find.byKey(const Key('nextService.dialog')), findsNothing);
      expect(find.byKey(const Key('maintenance.saved')), findsOneWidget);
    });

    testWidgets('an attachment is saved only after it was uploaded', (
      tester,
    ) async {
      final h = _Harness();
      await h.start(tester);
      h.picker.result = PickedAttachment(
        bytes: testPngBytes,
        type: AttachmentType.pdf,
        name: 'invoice.pdf',
      );
      h.fileStore.uploadFailure = DataFailure.network;

      await _tap(tester, find.byKey(const Key('dashboard.addMaintenance')));
      await _choose(
        tester,
        'maintenanceForm.type',
        h.l10n.maintenanceTypeLabel(MaintenanceEventType.repair),
      );
      await _tap(tester, find.byKey(const Key('maintenanceForm.chooseFile')));
      expect(h.picker.fileRequests, 1);
      expect(
        find.byKey(const Key('maintenanceForm.pickedAttachment')),
        findsOneWidget,
      );

      // Upload fails: nothing is saved and no upload is reported.
      await _tap(tester, find.byKey(const Key('maintenanceForm.save')));
      expect(h.maintenance.table.saveCalls, 0);
      expect(h.fileStore.files, isEmpty);
      expect(find.byKey(const Key('maintenanceForm.error')), findsOneWidget);
      expect(find.byKey(const Key('maintenanceForm.save')), findsOneWidget);

      // Retry succeeds: the record points at the uploaded file.
      h.fileStore.uploadFailure = null;
      await _tap(tester, find.byKey(const Key('maintenanceForm.save')));
      final saved = h.maintenance.records('u1', 'v1').single;
      expect(saved.attachment, isNotNull);
      expect(saved.attachment!.type, AttachmentType.pdf);
      expect(h.fileStore.files.keys, [saved.attachment!.path]);
      expect(
        saved.attachment!.path,
        startsWith('users/u1/vehicles/v1/maintenance/${saved.id}/'),
      );
    });

    testWidgets('without file storage, attachments are not offered', (
      tester,
    ) async {
      final h = _Harness();
      await h.start(tester, withFiles: false);
      await _tap(tester, find.byKey(const Key('dashboard.addMaintenance')));
      await tester.ensureVisible(
        find.byKey(const Key('maintenanceForm.attachmentUnavailable')),
      );
      expect(find.byKey(const Key('maintenanceForm.chooseFile')), findsNothing);
    });
  });

  group('Fuel Log', () {
    testWidgets('two full refuels give a consumption result', (tester) async {
      final h = _Harness();
      await h.start(tester);
      expect(
        find.descendant(
          of: find.byKey(const Key('dashboard.fuel')),
          matching: find.text(h.l10n.fuelNotEnoughData),
        ),
        findsOneWidget,
      );

      // FUEL-FR-02: zero litres is rejected.
      await _addRefuel(tester, liters: '0', amount: '250', odometer: '10000');
      expect(h.fuel.table.saveCalls, 0);
      await _enter(tester, 'fuelForm.liters', '40');
      await _tap(tester, find.byKey(const Key('fuelForm.save')));
      expect(h.fuel.records('u1', 'v1'), hasLength(1));
      expect(h.fuel.records('u1', 'v1').single.details.fullTank, isTrue);

      await _addRefuel(tester, liters: '30', amount: '200', odometer: '10450');
      expect(h.fuel.records('u1', 'v1'), hasLength(2));
      final value = find.byKey(const Key('dashboard.fuelValue'));
      await tester.ensureVisible(value);
      expect(
        tester.widget<Text>(value).data,
        contains('15'),
        reason: '450 km / 30 L',
      );

      // The refuels are costs under Fuel (EXP-FR-07).
      expect(
        find.descendant(
          of: find.byKey(const Key('dashboard.monthExpenses')),
          matching: find.byKey(const Key('expenses.category.fuel')),
        ),
        findsOneWidget,
      );

      await _tap(tester, find.byKey(const Key('dashboard.openFuelLog')));
      expect(find.byKey(const Key('fuel.consumption')), findsOneWidget);
      expect(find.byKey(const Key('fuel.trendNotEnough')), findsOneWidget);
    });

    void seedRefuels(_Harness h) {
      for (final (id, days, odometer) in [('f1', 5, 10000), ('f2', 2, 10450)]) {
        h.fuel.seed(
          'u1',
          FuelRecord(
            id: id,
            vehicleId: 'v1',
            details: FuelDetails(
              refueledAt: today.subtract(Duration(days: days)),
              liters: 30,
              amountAgorot: 20000,
              odometerKm: odometer,
            ),
          ),
        );
      }
    }

    Future<void> openLogFromDetails(WidgetTester tester) async {
      await _tap(tester, find.byKey(const Key('dashboard.vehicleDetails')));
      await _tap(tester, find.byKey(const Key('vehicleDetails.fuel')));
    }

    testWidgets('FUEL §9.1: a refuel has a required time, shown in the list '
        'and kept when edited', (tester) async {
      final h = _Harness();
      final at = today
          .subtract(const Duration(days: 1))
          .add(const Duration(hours: 7, minutes: 5));
      h.fuel.seed(
        'u1',
        FuelRecord(
          id: 'f1',
          vehicleId: 'v1',
          details: FuelDetails(
            refueledAt: at,
            liters: 30,
            amountAgorot: 20000,
            odometerKm: 10000,
          ),
        ),
      );
      await h.start(tester);

      // A new refuel offers the time field (default: now).
      await _tap(tester, find.byKey(const Key('dashboard.addFuel')));
      expect(find.byKey(const Key('fuelForm.time')), findsOneWidget);
      await _tap(tester, find.byKey(const Key('fuelForm.cancel')));

      await openLogFromDetails(tester);
      final tile = find.byKey(const Key('fuel.record.f1'));
      expect(
        find.descendant(of: tile, matching: find.textContaining('07:05')),
        findsOneWidget,
      );

      await _tap(tester, tile);
      expect(
        find.descendant(
          of: find.byKey(const Key('fuelForm.time')),
          matching: find.text('07:05'),
        ),
        findsOneWidget,
      );
      await _enter(tester, 'fuelForm.liters', '31');
      await _tap(tester, find.byKey(const Key('fuelForm.save')));
      final saved = h.fuel.records('u1', 'v1').single.details;
      expect(saved.refueledAt, at);
      expect(saved.liters, 31);
    });

    for (final (type, powertrain) in [
      (VehicleType.petrol, null),
      (VehicleType.diesel, null),
      (VehicleType.hybrid, Powertrain.electricPetrol),
    ]) {
      testWidgets('GAR-AC-13: ${type.name} has refuels and km per litre', (
        tester,
      ) async {
        final h = _Harness(type: type, powertrain: powertrain);
        seedRefuels(h);
        await h.start(tester);
        expect(find.byKey(const Key('dashboard.addFuel')), findsOneWidget);
        expect(find.byKey(const Key('dashboard.fuel')), findsOneWidget);
        await openLogFromDetails(tester);
        expect(find.byKey(const Key('fuel.add')), findsOneWidget);
        expect(find.byKey(const Key('fuel.consumption')), findsOneWidget);
        expect(find.byKey(const Key('fuel.trend')), findsOneWidget);
        expect(find.byKey(const Key('fuel.result.f2')), findsOneWidget);
      });
    }

    testWidgets('GAR-AC-13, FR-018: a plug-in hybrid has refuels but no km '
        'per litre', (tester) async {
      final h = _Harness(
        type: VehicleType.plugInHybrid,
        powertrain: Powertrain.electricPetrol,
      );
      seedRefuels(h);
      await h.start(tester);
      expect(find.byKey(const Key('dashboard.addFuel')), findsOneWidget);
      expect(find.byKey(const Key('dashboard.openFuelLog')), findsOneWidget);
      expect(find.byKey(const Key('dashboard.fuel')), findsNothing);
      await openLogFromDetails(tester);
      expect(find.byKey(const Key('fuel.add')), findsOneWidget);
      expect(find.byKey(const Key('fuel.record.f2')), findsOneWidget);
      expect(find.byKey(const Key('fuel.consumption')), findsNothing);
      expect(find.byKey(const Key('fuel.trend')), findsNothing);
      expect(find.byKey(const Key('fuel.result.f2')), findsNothing);
    });

    testWidgets('GAR-AC-13: an electric vehicle gets no refuels', (
      tester,
    ) async {
      final h = _Harness(type: VehicleType.electric);
      await h.start(tester);
      expect(find.byKey(const Key('dashboard.addFuel')), findsNothing);
      expect(find.byKey(const Key('dashboard.fuel')), findsNothing);
      expect(find.byKey(const Key('dashboard.addExpense')), findsOneWidget);
      expect(find.byKey(const Key('dashboard.addMaintenance')), findsOneWidget);
      await openLogFromDetails(tester);
      expect(find.byKey(const Key('fuel.empty')), findsNothing);
      expect(find.byKey(const Key('charging.empty')), findsOneWidget);
      expect(find.byKey(const Key('fuel.add')), findsNothing);
      expect(find.byKey(const Key('fuel.emptyAdd')), findsNothing);
      expect(find.byKey(const Key('fuel.consumption')), findsNothing);
    });

    testWidgets('GAR-AC-15: changing the type to electric keeps the refuels, '
        'their costs and editing them', (tester) async {
      final h = _Harness();
      seedRefuels(h);
      await h.start(tester);
      await _tap(tester, find.byKey(const Key('dashboard.vehicleDetails')));
      await _tap(tester, find.byKey(const Key('vehicleDetails.menu')));
      await _tap(tester, find.byKey(const Key('vehicleMenu.edit')));
      await _choose(tester, 'vehicleForm.type', h.l10n.vehicleTypeElectric);
      await _tap(tester, find.byKey(const Key('vehicleForm.save')));
      expect(h.vehicles.byId('v1')!.details.vehicleType, VehicleType.electric);
      expect(h.fuel.records('u1', 'v1'), hasLength(2));

      await _dismissSnackBars(tester);
      await _tap(tester, find.byKey(const Key('vehicleDetails.fuel')));
      expect(find.byKey(const Key('fuel.add')), findsNothing);
      expect(find.byKey(const Key('fuel.consumption')), findsNothing);
      expect(find.byKey(const Key('fuel.result.f2')), findsNothing);
      await _tap(tester, find.byKey(const Key('fuel.record.f2')));
      await _enter(tester, 'fuelForm.liters', '31');
      await _tap(tester, find.byKey(const Key('fuelForm.save')));
      expect(
        h.fuel.records('u1', 'v1').map((r) => r.details.liters),
        containsAll([30, 31]),
      );
    });

    testWidgets('a lower odometer must be corrected or confirmed', (
      tester,
    ) async {
      final h = _Harness();
      h.fuel.seed(
        'u1',
        FuelRecord(
          id: 'f0',
          vehicleId: 'v1',
          details: FuelDetails(
            refueledAt: today.subtract(const Duration(days: 3)),
            liters: 40,
            amountAgorot: 28000,
            odometerKm: 10000,
          ),
        ),
      );
      await h.start(tester);

      await _addRefuel(tester, liters: '30', amount: '200', odometer: '9000');
      expect(find.byKey(const Key('fuel.decreaseDialog')), findsOneWidget);
      expect(h.fuel.records('u1', 'v1'), hasLength(1));

      // Correct: back to the form with nothing saved.
      await _tap(tester, find.byKey(const Key('fuel.decreaseCorrect')));
      expect(find.byKey(const Key('fuelForm.odometer')), findsOneWidget);
      expect(h.fuel.records('u1', 'v1'), hasLength(1));

      // Confirm: saved and flagged, excluded from the calculation.
      await _tap(tester, find.byKey(const Key('fuelForm.save')));
      await _tap(tester, find.byKey(const Key('fuel.decreaseConfirm')));
      final added = h.fuel.records('u1', 'v1').firstWhere((r) => r.id != 'f0');
      expect(added.details.odometerKm, 9000);
      expect(added.details.odometerDecreaseConfirmed, isTrue);
    });
  });

  group('Expenses', () {
    testWidgets('add an expense; the summary combines all costs once', (
      tester,
    ) async {
      final h = _Harness();
      h.fuel.seed(
        'u1',
        FuelRecord(
          id: 'f1',
          vehicleId: 'v1',
          details: FuelDetails(
            refueledAt: today,
            liters: 40,
            amountAgorot: 30000,
            odometerKm: 10000,
          ),
        ),
      );
      await h.start(tester);

      await _tap(tester, find.byKey(const Key('dashboard.addExpense')));
      // EXP-FR-03: a positive amount and a category are required.
      await _enter(tester, 'expenseForm.amount', '-5');
      await _tap(tester, find.byKey(const Key('expenseForm.save')));
      expect(h.expenses.table.saveCalls, 0);

      await _enter(tester, 'expenseForm.amount', '1200');
      await _choose(
        tester,
        'expenseForm.category',
        h.l10n.expenseCategoryName(ExpenseCategory.insurance),
      );
      await _tap(tester, find.byKey(const Key('expenseForm.save')));
      final saved = h.expenses.expenses('u1', 'v1').single;
      expect(saved.details.amountAgorot, 120000);
      expect(saved.details.category, ExpenseCategory.insurance);
      expect(saved.details.date, today);

      // Total: ₪1,200 + ₪300 fuel.
      final total = find.descendant(
        of: find.byKey(const Key('dashboard.monthExpenses')),
        matching: find.byKey(const Key('expenses.total')),
      );
      await tester.ensureVisible(total);
      expect(tester.widget<Text>(total).data, contains('1,500.00'));

      await _tap(tester, find.byKey(const Key('dashboard.viewExpenses')));
      expect(
        find.byKey(Key('expenses.entry.expense/${saved.id}')),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('expenses.entry.fuel/f1')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const Key('expenses.entry.fuel/f1')), findsOneWidget);

      // Edit from the list; the same expense is updated.
      await _tap(tester, find.byKey(Key('expenses.entry.expense/${saved.id}')));
      await _enter(tester, 'expenseForm.amount', '1000');
      await _tap(tester, find.byKey(const Key('expenseForm.save')));
      expect(
        h.expenses.expenses('u1', 'v1').single.details.amountAgorot,
        100000,
      );
    });

    testWidgets('a note too long for the server is caught in the form '
        '(emoji count 2)', (tester) async {
      final h = _Harness();
      await h.start(tester);
      await _tap(tester, find.byKey(const Key('dashboard.addExpense')));
      await _enter(tester, 'expenseForm.amount', '50');
      await _choose(
        tester,
        'expenseForm.category',
        h.l10n.expenseCategoryName(ExpenseCategory.other),
      );
      // 51 emoji: 51 characters on screen, 102 as stored.
      await _enter(tester, 'expenseForm.note', '\u{1F600}' * 51);
      await tester.pumpAndSettle();
      expect(find.text(h.l10n.recordTextTooLong(100)), findsOneWidget);
      expect(find.text('\u2066102/100\u2069'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('expenseForm.save')));
      expect(h.expenses.table.saveCalls, 0);

      // 50 emoji (100 as stored) fit.
      await _enter(tester, 'expenseForm.note', '\u{1F600}' * 50);
      await tester.pumpAndSettle();
      expect(find.text(h.l10n.recordTextTooLong(100)), findsNothing);
      await _tap(tester, find.byKey(const Key('expenseForm.save')));
      expect(
        h.expenses.expenses('u1', 'v1').single.details.note,
        '\u{1F600}' * 50,
      );
    });

    testWidgets('a month without costs shows "No data"', (tester) async {
      final h = _Harness();
      await h.start(tester);
      await tester.ensureVisible(
        find.byKey(const Key('dashboard.viewExpenses')),
      );
      expect(find.byKey(const Key('expenses.noData')), findsOneWidget);
      await _tap(tester, find.byKey(const Key('dashboard.viewExpenses')));
      expect(find.byKey(const Key('expenses.noData')), findsOneWidget);
      await _tap(tester, find.byKey(const Key('expenses.previousMonth')));
      expect(find.byKey(const Key('expenses.noData')), findsOneWidget);
    });
  });
}
