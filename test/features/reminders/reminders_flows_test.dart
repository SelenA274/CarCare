// Service Reminders through the real screens, backed by in-memory fakes.
// Traceability: REM-FR-01/02/05/06/07/08/09/10/11; REM-AC-03/04/05/09/10/11;
// D5, D6, D10, D11, D12.
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/features/maintenance/domain/maintenance_record.dart';
import 'package:car_care/features/maintenance/presentation/maintenance_messages.dart';
import 'package:car_care/features/reminders/application/reminder_notifier.dart';
import 'package:car_care/features/reminders/domain/reminder.dart';
import 'package:car_care/features/reminders/domain/reminder_schedule.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/formatting/calendar_date.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_notifier.dart';
import '../../helpers/fake_record_repositories.dart';
import '../../helpers/fake_vehicle_repository.dart';
import '../../helpers/pump_app.dart';

const _en = Locale('en');
const _he = Locale('he');

final DateTime _today = CalendarDate.today();
DateTime _day(int offset) =>
    DateTime(_today.year, _today.month, _today.day + offset);

Reminder _reminder(
  String id, {
  required int dueIn,
  String vehicleId = 'v1',
  ReminderStatus status = ReminderStatus.active,
  String? completedRecordId,
}) {
  final type = switch (id) {
    'insurance' => ReminderType.insurance,
    'license' => ReminderType.license,
    _ => ReminderType.nextService,
  };
  return Reminder(
    id: id,
    vehicleId: vehicleId,
    type: type,
    dueDate: _day(dueIn),
    status: status,
    sourceId: switch (type) {
      ReminderType.insurance => 'insuranceExpiry',
      ReminderType.license => 'licenseExpiry',
      ReminderType.nextService => id.substring('nextService_'.length),
    },
    completedRecordId: completedRecordId,
  );
}

class _Harness {
  _Harness({
    List<Vehicle>? vehicles,
    NotificationPermission permission = NotificationPermission.granted,
    String? launchPayload,
  }) : vehicles = FakeVehicleRepository(
         initial: vehicles ?? [testVehicle(id: 'v1')],
       ),
       notifier = FakeReminderNotifier(
         current: permission,
         launchPayload: launchPayload,
       ) {
    reminders.onRecordSaved = maintenance.seed;
  }

  final auth = FakeAuthRepository(initialUser: const AuthUser(uid: 'u1'));
  final FakeVehicleRepository vehicles;
  final FakeReminderNotifier notifier;
  final reminders = FakeReminderRepository();
  late final maintenance = FakeMaintenanceRepository(reminders: reminders);
  late AppLocalizations l10n;

  void seed(List<Reminder> list) {
    for (final r in list) {
      reminders.seed('u1', r);
    }
  }

  Reminder? stored(String id, {String vehicleId = 'v1'}) =>
      reminders.stored['u1/$vehicleId']?[id];

  Future<void> start(WidgetTester tester, {Locale locale = _en}) async {
    addTearDown(auth.dispose);
    addTearDown(vehicles.dispose);
    addTearDown(notifier.dispose);
    l10n = await l10nFor(locale);
    await pumpCarCareApp(
      tester,
      repository: auth,
      locale: locale,
      size: PhoneSizes.large,
      garageServices: fakeGarageServices(
        vehicles: vehicles,
        maintenance: maintenance,
        reminders: reminders,
        notifications: notifier,
      ),
    );
    await _settleSync(tester);
  }
}

/// Lets the notification sync's debounce run.
Future<void> _settleSync(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openRemindersScreen(WidgetTester tester) =>
    _tap(tester, find.byKey(const Key('dashboard.allReminders')));

Future<void> _openTab(WidgetTester tester, String name) =>
    _tap(tester, find.byKey(Key('reminders.tab.$name')));

final _standardSet = [
  _reminder('insurance', dueIn: 10),
  _reminder('license', dueIn: -3),
  _reminder('nextService_m1', dueIn: 40),
  _reminder('nextService_m2', dueIn: 60),
  _reminder('nextService_m3', dueIn: 90),
  _reminder(
    'nextService_m0',
    dueIn: -100,
    status: ReminderStatus.completed,
    completedRecordId: 'm9',
  ),
];

void main() {
  group('dashboard (REM-FR-09, REM-AC-09, D10)', () {
    testWidgets('overdue first, marked in text, then the next 3', (
      tester,
    ) async {
      final h = _Harness()..seed(_standardSet);
      await h.start(tester);
      final card = find.byKey(const Key('dashboard.reminders'));
      expect(card, findsOneWidget);
      Finder inCard(String id) =>
          find.descendant(of: card, matching: find.byKey(Key('reminder.$id')));
      for (final id in [
        'license',
        'insurance',
        'nextService_m1',
        'nextService_m2',
      ]) {
        expect(inCard(id), findsOneWidget, reason: id);
      }
      expect(inCard('nextService_m3'), findsNothing, reason: 'only 3');
      expect(inCard('nextService_m0'), findsNothing, reason: 'completed');
      // Overdue is said in words, not only colour (NFR-07).
      expect(
        find.descendant(
          of: inCard('license'),
          matching: find.text(h.l10n.reminderStateOverdue),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: inCard('license'),
          matching: find.textContaining(h.l10n.reminderDaysOverdue(3)),
        ),
        findsOneWidget,
      );
    });

    testWidgets('empty state', (tester) async {
      final h = _Harness();
      await h.start(tester);
      expect(find.byKey(const Key('dashboard.remindersEmpty')), findsOneWidget);
    });

    testWidgets('notifications are scheduled for the signed-in user', (
      tester,
    ) async {
      final h = _Harness()..seed(_standardSet);
      await h.start(tester);
      // insurance (+10), m1 (+40), m2 (+60), m3 (+90): two each.
      expect(h.notifier.scheduled, hasLength(8));
      expect(
        h.notifier.scheduled.values.every((n) => n.fireAt.hour == 9),
        isTrue,
      );
    });
  });

  group('SCR-09 (REM-FR-08, REM-AC-10)', () {
    testWidgets('each reminder in its tab, with counts and empty states', (
      tester,
    ) async {
      final h = _Harness()
        ..seed([
          ..._standardSet,
          _reminder(
            'nextService_m4',
            dueIn: 5,
            status: ReminderStatus.cancelled,
          ),
        ]);
      await h.start(tester);
      await _openRemindersScreen(tester);

      expect(
        find.text(h.l10n.remindersTabWithCount(h.l10n.remindersTabUpcoming, 5)),
        findsOneWidget,
      );
      expect(
        find.text(h.l10n.remindersTabWithCount(h.l10n.remindersTabOverdue, 1)),
        findsOneWidget,
      );
      expect(
        find.text(
          h.l10n.remindersTabWithCount(h.l10n.remindersTabCompleted, 1),
        ),
        findsOneWidget,
      );
      final upcoming = find.byKey(const Key('reminders.upcomingList'));
      expect(
        find.descendant(
          of: upcoming,
          matching: find.byKey(const Key('reminder.nextService_m4')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('reminder.nextService_m4')),
          matching: find.text(h.l10n.reminderStateDisabled),
        ),
        findsOneWidget,
        reason: 'a turned-off reminder stays listed, labelled Off',
      );

      await _openTab(tester, 'overdue');
      expect(find.byKey(const Key('reminder.license')), findsOneWidget);
      expect(find.byKey(const Key('reminder.insurance')), findsNothing);

      await _openTab(tester, 'completed');
      expect(find.byKey(const Key('reminder.nextService_m0')), findsOneWidget);
    });

    testWidgets('empty tabs say so', (tester) async {
      final h = _Harness();
      await h.start(tester);
      await _openRemindersScreen(tester);
      expect(find.text(h.l10n.remindersEmptyUpcomingTitle), findsOneWidget);
      await _openTab(tester, 'overdue');
      expect(find.text(h.l10n.remindersEmptyOverdueTitle), findsOneWidget);
      await _openTab(tester, 'completed');
      expect(find.text(h.l10n.remindersEmptyCompletedTitle), findsOneWidget);
    });

    testWidgets('vehicle selector: active vehicles only (D10, D11)', (
      tester,
    ) async {
      final h =
          _Harness(
            vehicles: [
              testVehicle(id: 'v1'),
              testVehicle(id: 'v2', make: 'Mazda', model: '3'),
              testVehicle(
                id: 'v3',
                make: 'Kia',
                model: 'Picanto',
                status: VehicleStatus.archived,
              ),
            ],
          )..seed([
            _reminder('insurance', dueIn: 10),
            _reminder('license', dueIn: 20, vehicleId: 'v2'),
            _reminder('license', dueIn: 30, vehicleId: 'v3'),
          ]);
      await h.start(tester);
      await _openRemindersScreen(tester);
      expect(find.byKey(const Key('reminder.insurance')), findsOneWidget);
      await _tap(tester, find.byKey(const Key('reminders.vehicleSelector')));
      expect(find.text('Kia Picanto (2020)'), findsNothing);
      await tester.tap(find.text('Mazda 3 (2020)').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reminder.insurance')), findsNothing);
      expect(find.byKey(const Key('reminder.license')), findsOneWidget);
    });

    testWidgets('loading failure with retry (NFR-12)', (tester) async {
      final h = _Harness();
      h.reminders.watchFailure = DataFailure.network;
      await h.start(tester);
      await _openRemindersScreen(tester);
      expect(find.byKey(const Key('records.loadError')), findsOneWidget);
      h.reminders.watchFailure = null;
      h.seed([_reminder('insurance', dueIn: 10)]);
      await _tap(tester, find.byKey(const Key('records.retry')));
      expect(find.byKey(const Key('reminder.insurance')), findsOneWidget);
    });

    testWidgets('Hebrew, right to left', (tester) async {
      final h = _Harness()..seed([_reminder('license', dueIn: -2)]);
      await h.start(tester, locale: _he);
      await _openRemindersScreen(tester);
      expect(find.text(h.l10n.remindersTitle), findsWidgets);
      expect(
        Directionality.of(
          tester.element(find.byKey(const Key('reminders.tabs'))),
        ),
        TextDirection.rtl,
      );
      await _openTab(tester, 'overdue');
      expect(find.text(h.l10n.reminderStateOverdue), findsWidgets);
    });
  });

  group('permission (REM-FR-06, REM-AC-04, D6)', () {
    testWidgets('never asked at start; the banner asks on request', (
      tester,
    ) async {
      final h = _Harness(permission: NotificationPermission.notRequested);
      await h.start(tester);
      expect(h.notifier.requestCalls, 0, reason: 'not at app start');
      await _openRemindersScreen(tester);
      expect(find.byKey(const Key('reminders.permissionAsk')), findsOneWidget);
      await _tap(tester, find.byKey(const Key('reminders.permissionAction')));
      expect(h.notifier.requestCalls, 1);
      expect(find.byKey(const Key('reminders.permissionBanner')), findsNothing);
    });

    testWidgets('declined: explanation and the way to the settings', (
      tester,
    ) async {
      final h = _Harness(permission: NotificationPermission.denied)
        ..seed([_reminder('insurance', dueIn: 10)]);
      await h.start(tester);
      await _openRemindersScreen(tester);
      expect(find.text(h.l10n.notificationsOffBanner), findsOneWidget);
      // Reminders are still shown in the app.
      expect(find.byKey(const Key('reminder.insurance')), findsOneWidget);
      await _tap(tester, find.byKey(const Key('reminders.permissionAction')));
      expect(h.notifier.settingsCalls, 1);
      expect(h.notifier.requestCalls, 0);
    });

    testWidgets('granted: no banner', (tester) async {
      final h = _Harness();
      await h.start(tester);
      await _openRemindersScreen(tester);
      expect(find.byKey(const Key('reminders.permissionBanner')), findsNothing);
    });

    testWidgets('exact alarms not allowed: banner, explanation, settings; '
        'gone once allowed', (tester) async {
      final h = _Harness();
      h.notifier
        ..exactAllowed = false
        ..exactAfterRequest = true;
      await h.start(tester);
      await _openRemindersScreen(tester);
      expect(find.byKey(const Key('reminders.permissionBanner')), findsNothing);
      expect(find.text(h.l10n.exactAlarmsBanner), findsOneWidget);
      await _tap(tester, find.byKey(const Key('reminders.exactAction')));
      expect(find.byKey(const Key('exactAlarms.prompt')), findsOneWidget);
      await _tap(tester, find.byKey(const Key('exactAlarms.promptAllow')));
      expect(h.notifier.exactRequestCalls, 1);
      expect(find.byKey(const Key('reminders.exactBanner')), findsNothing);
    });
  });

  group('details (REM-FR-05, REM-FR-01)', () {
    Future<void> openDetails(WidgetTester tester, String id) =>
        _tap(tester, find.byKey(Key('reminder.$id')).first);

    testWidgets('insurance: mark as done after confirming (D5)', (
      tester,
    ) async {
      final h = _Harness()..seed([_reminder('insurance', dueIn: 10)]);
      await h.start(tester);
      await openDetails(tester, 'insurance');
      expect(find.text(h.l10n.reminderNotificationsSchedule), findsOneWidget);
      expect(find.text(h.l10n.reminderFromVehicleNote), findsOneWidget);
      await _tap(tester, find.byKey(const Key('reminder.markDone')));
      expect(find.byKey(const Key('reminder.confirmDone')), findsOneWidget);
      await _tap(tester, find.byKey(const Key('reminder.confirmDoneCancel')));
      expect(h.stored('insurance')!.status, ReminderStatus.active);

      await _tap(tester, find.byKey(const Key('reminder.markDone')));
      await _tap(tester, find.byKey(const Key('reminder.confirmDoneOk')));
      expect(h.stored('insurance')!.status, ReminderStatus.completed);
      expect(find.byKey(const Key('reminder.completed')), findsOneWidget);
      expect(find.text(h.l10n.reminderStateCompleted), findsWidgets);
      expect(find.byKey(const Key('reminder.markDone')), findsNothing);
      // Its notifications are cancelled.
      await _settleSync(tester);
      expect(h.notifier.scheduled, isEmpty);
    });

    testWidgets('REM-AC-11: no network – message, nothing looks saved', (
      tester,
    ) async {
      final h = _Harness()..seed([_reminder('insurance', dueIn: 10)]);
      await h.start(tester);
      await openDetails(tester, 'insurance');
      h.reminders.failure = DataFailure.network;
      await _tap(tester, find.byKey(const Key('reminder.markDone')));
      await _tap(tester, find.byKey(const Key('reminder.confirmDoneOk')));
      expect(find.byKey(const Key('reminder.error')), findsOneWidget);
      expect(find.byKey(const Key('reminder.completed')), findsNothing);
      expect(find.byKey(const Key('reminder.markDone')), findsOneWidget);
      expect(h.stored('insurance')!.status, ReminderStatus.active);
    });

    testWidgets('turn off and on (REM-FR-01)', (tester) async {
      final h = _Harness()..seed([_reminder('license', dueIn: 10)]);
      await h.start(tester);
      expect(h.notifier.scheduled, hasLength(2));
      await openDetails(tester, 'license');
      await _tap(tester, find.byKey(const Key('reminder.turnOff')));
      expect(h.stored('license')!.status, ReminderStatus.cancelled);
      expect(find.byKey(const Key('reminder.turnedOff')), findsOneWidget);
      expect(find.text(h.l10n.reminderDisabledNote), findsOneWidget);
      await _settleSync(tester);
      expect(h.notifier.scheduled, isEmpty);

      await _tap(tester, find.byKey(const Key('reminder.turnOn')));
      expect(h.stored('license')!.status, ReminderStatus.active);
      await _settleSync(tester);
      expect(h.notifier.scheduled, hasLength(2));
    });

    testWidgets('overdue: explained, can still be marked as done '
        '(REM-FR-07)', (tester) async {
      final h = _Harness()..seed([_reminder('license', dueIn: -5)]);
      await h.start(tester);
      await openDetails(tester, 'license');
      expect(find.text(h.l10n.reminderOverdueNote), findsOneWidget);
      expect(find.text(h.l10n.reminderNotificationsNone), findsOneWidget);
      expect(find.byKey(const Key('reminder.markDone')), findsOneWidget);
    });

    testWidgets('REM-AC-03: next service – the service is saved and the '
        'reminder completed, linked to it', (tester) async {
      final h = _Harness()..seed([_reminder('nextService_m1', dueIn: 2)]);
      await h.start(tester);
      await openDetails(tester, 'nextService_m1');
      await _tap(tester, find.byKey(const Key('reminder.markDone')));

      expect(find.text(h.l10n.reminderCompleteServiceTitle), findsOneWidget);
      expect(find.byKey(const Key('maintenanceForm.note')), findsOneWidget);
      expect(
        find.text(
          h.l10n.maintenanceTypeLabel(MaintenanceEventType.periodicService),
        ),
        findsOneWidget,
        reason: 'preset to a periodic service',
      );
      await tester.enterText(
        find.byKey(const Key('maintenanceForm.cost')),
        '450',
      );
      await _tap(tester, find.byKey(const Key('maintenanceForm.save')));

      // The next-service suggestion follows a periodic service (FR-036).
      expect(find.byKey(const Key('nextService.dialog')), findsOneWidget);
      await _tap(tester, find.byKey(const Key('nextService.decline')));

      final done = h.stored('nextService_m1')!;
      expect(done.status, ReminderStatus.completed);
      expect(done.completedRecordId, isNotNull);
      final record = h.maintenance
          .records('u1', 'v1')
          .singleWhere((r) => r.id == done.completedRecordId);
      expect(record.details.type, MaintenanceEventType.periodicService);
      expect(record.details.costAgorot, 45000);

      expect(find.byKey(const Key('reminder.openRecord')), findsOneWidget);
      // D12: the record deleted later – the reminder stays completed.
      await h.maintenance.deleteRecord(
        ownerId: 'u1',
        vehicleId: 'v1',
        recordId: record.id,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reminder.recordDeleted')), findsOneWidget);
      expect(h.stored('nextService_m1')!.status, ReminderStatus.completed);
    });

    testWidgets('next service: a failed completion keeps the form', (
      tester,
    ) async {
      final h = _Harness()..seed([_reminder('nextService_m1', dueIn: 2)]);
      await h.start(tester);
      await openDetails(tester, 'nextService_m1');
      await _tap(tester, find.byKey(const Key('reminder.markDone')));
      h.reminders.failure = DataFailure.network;
      await _tap(tester, find.byKey(const Key('maintenanceForm.save')));
      expect(find.byKey(const Key('maintenanceForm.error')), findsOneWidget);
      expect(h.stored('nextService_m1')!.status, ReminderStatus.active);
      expect(h.maintenance.records('u1', 'v1'), isEmpty);
    });

    testWidgets('a removed reminder says so', (tester) async {
      final h = _Harness()..seed([_reminder('insurance', dueIn: 10)]);
      await h.start(tester);
      await openDetails(tester, 'insurance');
      h.reminders.stored['u1/v1']!.remove('insurance');
      h.reminders.seed('u1', _reminder('license', dueIn: 30));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reminder.notFound')), findsOneWidget);
    });
  });

  group('notification taps (REM-FR-05)', () {
    String payload(String owner, String vehicle, String id) =>
        ReminderPayload.encode(
          ownerId: owner,
          vehicleId: vehicle,
          reminderId: id,
        );

    testWidgets('a tap opens the reminder', (tester) async {
      final h = _Harness()..seed([_reminder('insurance', dueIn: 1)]);
      await h.start(tester);
      h.notifier.tap(payload('u1', 'v1', 'insurance'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reminder.details')), findsOneWidget);
      expect(find.text(h.l10n.reminderTypeInsurance), findsWidgets);
    });

    testWidgets('the notification that started the app opens the reminder', (
      tester,
    ) async {
      final h = _Harness(launchPayload: payload('u1', 'v1', 'license'))
        ..seed([_reminder('license', dueIn: 0)]);
      await h.start(tester);
      expect(find.byKey(const Key('reminder.details')), findsOneWidget);
      expect(find.text(h.l10n.reminderTypeLicense), findsWidgets);
    });

    testWidgets("another account's notification opens nothing", (tester) async {
      final h = _Harness()..seed([_reminder('insurance', dueIn: 1)]);
      await h.start(tester);
      h.notifier.tap(payload('someone-else', 'v1', 'insurance'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reminder.details')), findsNothing);
    });

    testWidgets('an archived vehicle: unavailable (D11)', (tester) async {
      final h = _Harness(
        vehicles: [
          testVehicle(id: 'v1'),
          testVehicle(id: 'v2', status: VehicleStatus.archived),
        ],
      );
      await h.start(tester);
      h.notifier.tap(payload('u1', 'v2', 'insurance'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reminder.details')), findsNothing);
      expect(
        find.byKey(const Key('reminder.unavailableSnack')),
        findsOneWidget,
      );
    });
  });

  group('asking in context (D6, REM-AC-04, REM-AC-07)', () {
    Future<void> logPeriodicService(WidgetTester tester) async {
      await _tap(tester, find.byKey(const Key('dashboard.addMaintenance')));
      await _tap(tester, find.byKey(const Key('maintenanceForm.type')));
      final l10n = await l10nFor(_en);
      await tester.tap(
        find
            .text(
              l10n.maintenanceTypeLabel(MaintenanceEventType.periodicService),
            )
            .last,
      );
      await tester.pumpAndSettle();
      await _tap(tester, find.byKey(const Key('maintenanceForm.save')));
      await _tap(tester, find.byKey(const Key('nextService.accept')));
    }

    testWidgets('after accepting a reminder: explanation, then the system '
        'dialog; once only', (tester) async {
      final h = _Harness(permission: NotificationPermission.notRequested);
      await h.start(tester);
      await logPeriodicService(tester);
      expect(find.byKey(const Key('notifications.prompt')), findsOneWidget);
      await _tap(tester, find.byKey(const Key('notifications.promptAllow')));
      expect(h.notifier.requestCalls, 1);
      // REM-AC-07: the reminder exists and is scheduled.
      await _settleSync(tester);
      expect(h.notifier.scheduled, hasLength(2));

      h.notifier.current = NotificationPermission.notRequested;
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      await logPeriodicService(tester);
      expect(find.byKey(const Key('notifications.prompt')), findsNothing);
    });

    testWidgets('notifications allowed: exact alarms explained once, then '
        'the system screen; reminders rescheduled exactly', (tester) async {
      final h = _Harness(permission: NotificationPermission.notRequested);
      h.notifier
        ..exactAllowed = false
        ..exactAfterRequest = true;
      await h.start(tester);
      await logPeriodicService(tester);
      await _tap(tester, find.byKey(const Key('notifications.promptAllow')));
      expect(find.byKey(const Key('exactAlarms.prompt')), findsOneWidget);
      await _tap(tester, find.byKey(const Key('exactAlarms.promptAllow')));
      expect(h.notifier.exactRequestCalls, 1);
      // Back from the system screen: the app resumes and reschedules.
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await _settleSync(tester);
      expect(h.notifier.scheduled, hasLength(2));
      expect(h.notifier.exactById.values, everyElement(isTrue));

      h.notifier.exactAllowed = false;
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      await logPeriodicService(tester);
      expect(find.byKey(const Key('exactAlarms.prompt')), findsNothing);
    });

    testWidgets('exact alarms "Not now": approximate, settings not opened', (
      tester,
    ) async {
      final h = _Harness();
      h.notifier.exactAllowed = false;
      await h.start(tester);
      await logPeriodicService(tester);
      await _tap(tester, find.byKey(const Key('exactAlarms.promptLater')));
      expect(h.notifier.exactRequestCalls, 0);
      await _settleSync(tester);
      expect(h.notifier.scheduled, hasLength(2));
      expect(h.notifier.exactById.values, everyElement(isFalse));
    });

    testWidgets('"Not now" does not ask the system', (tester) async {
      final h = _Harness(permission: NotificationPermission.notRequested);
      await h.start(tester);
      await logPeriodicService(tester);
      await _tap(tester, find.byKey(const Key('notifications.promptLater')));
      expect(h.notifier.requestCalls, 0);
    });

    testWidgets('declined: saved, with the explanation (REM-AC-04)', (
      tester,
    ) async {
      final h = _Harness(permission: NotificationPermission.denied);
      await h.start(tester);
      await logPeriodicService(tester);
      expect(
        find.byKey(const Key('notifications.deniedSaved')),
        findsOneWidget,
      );
      expect(h.reminders.reminders, hasLength(1));
    });
  });

  testWidgets('vehicle details link to the reminders', (tester) async {
    final h = _Harness()..seed([_reminder('insurance', dueIn: 10)]);
    await h.start(tester);
    await _tap(tester, find.byKey(const Key('dashboard.vehicleDetails')));
    await _tap(tester, find.byKey(const Key('vehicleDetails.reminders')));
    expect(find.byKey(const Key('reminders.tabs')), findsOneWidget);
  });

  testWidgets('sign-out removes the notifications from the device', (
    tester,
  ) async {
    final h = _Harness()..seed([_reminder('insurance', dueIn: 10)]);
    await h.start(tester);
    expect(h.notifier.scheduled, isNotEmpty);
    await h.auth.signOut();
    await tester.pumpAndSettle();
    expect(h.notifier.cancelAllCalls, 1);
    expect(h.notifier.scheduled, isEmpty);
  });
}
