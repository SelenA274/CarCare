// Layout and accessibility of the Service Reminders screens: small and
// large phones, Hebrew (RTL) and English, light and dark, text at 200%.
// Traceability: REM-NFR-04 (labels, 48×48 dp, contrast 4.5:1, not colour
// only), REM-NFR-07 / NFR-17.
import 'package:car_care/app/appearance/theme_preference.dart';
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/features/reminders/application/reminder_notifier.dart';
import 'package:car_care/features/reminders/domain/reminder.dart';
import 'package:car_care/shared/formatting/calendar_date.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_notifier.dart';
import '../../helpers/fake_record_repositories.dart';
import '../../helpers/fake_vehicle_repository.dart';
import '../../helpers/navigation.dart';
import '../../helpers/pump_app.dart';

enum _Screen { dashboard, reminders, overdueTab, details }

Future<void> _open(
  WidgetTester tester,
  _Screen screen, {
  required Locale locale,
  required ThemePreference theme,
  required Size size,
  required double textScale,
}) async {
  final today = CalendarDate.today();
  DateTime day(int d) => DateTime(today.year, today.month, today.day + d);
  final auth = FakeAuthRepository(initialUser: const AuthUser(uid: 'u1'));
  final vehicles = FakeVehicleRepository(
    initial: [
      testVehicle(id: 'v1'),
      testVehicle(id: 'v2', make: 'Mitsubishi', model: 'Outlander PHEV'),
    ],
  );
  final notifier = FakeReminderNotifier(current: NotificationPermission.denied);
  addTearDown(auth.dispose);
  addTearDown(vehicles.dispose);
  addTearDown(notifier.dispose);
  final reminders = FakeReminderRepository();
  for (final (id, type, due, status) in [
    ('insurance', ReminderType.insurance, day(3), ReminderStatus.active),
    ('license', ReminderType.license, day(-12), ReminderStatus.active),
    (
      'nextService_m1',
      ReminderType.nextService,
      day(120),
      ReminderStatus.cancelled,
    ),
    (
      'nextService_m0',
      ReminderType.nextService,
      day(-200),
      ReminderStatus.completed,
    ),
  ]) {
    reminders.seed(
      'u1',
      Reminder(
        id: id,
        vehicleId: 'v1',
        type: type,
        dueDate: due,
        status: status,
        sourceId: 'x',
      ),
    );
  }
  await pumpCarCareApp(
    tester,
    repository: auth,
    locale: locale,
    theme: theme,
    size: size,
    textScale: textScale,
    garageServices: fakeGarageServices(
      vehicles: vehicles,
      reminders: reminders,
      notifications: notifier,
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
  Future<void> tap(String key) async {
    final finder = find.byKey(Key(key)).first;
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  switch (screen) {
    case _Screen.dashboard:
      await tester.ensureVisible(find.byKey(const Key('dashboard.reminders')));
      await tester.pumpAndSettle();
    case _Screen.reminders:
      await openFromNav(tester, 'myCar.reminders');
    case _Screen.overdueTab:
      await openFromNav(tester, 'myCar.reminders');
      await tap('reminders.tab.overdue');
    case _Screen.details:
      await tap('reminder.license');
  }
}

void main() {
  const sizes = {'small': PhoneSizes.small, 'large': PhoneSizes.large};

  group('no overflow', () {
    for (final screen in _Screen.values) {
      for (final MapEntry(key: sizeName, value: size) in sizes.entries) {
        for (final locale in const [Locale('he'), Locale('en')]) {
          for (final scale in const [1.0, 2.0]) {
            final theme = scale == 1.0
                ? ThemePreference.light
                : ThemePreference.dark;
            testWidgets('${screen.name} $sizeName ${locale.languageCode} '
                'x$scale', (tester) async {
              await _open(
                tester,
                screen,
                locale: locale,
                theme: theme,
                size: size,
                textScale: scale,
              );
              expect(tester.takeException(), isNull);
              final scrollable = find.byType(Scrollable);
              if (scrollable.evaluate().isNotEmpty) {
                await tester.drag(scrollable.last, const Offset(0, -20000));
                await tester.pumpAndSettle();
              }
              expect(tester.takeException(), isNull);
            });
          }
        }
      }
    }
  });

  group('accessibility guidelines', () {
    for (final screen in _Screen.values) {
      for (final locale in const [Locale('he'), Locale('en')]) {
        for (final theme in const [
          ThemePreference.light,
          ThemePreference.dark,
        ]) {
          testWidgets('${screen.name} ${locale.languageCode} ${theme.name}', (
            tester,
          ) async {
            final handle = tester.ensureSemantics();
            await _open(
              tester,
              screen,
              locale: locale,
              theme: theme,
              size: PhoneSizes.standard,
              textScale: 1,
            );
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
            await expectLater(tester, meetsGuideline(textContrastGuideline));
            handle.dispose();
          });
        }
      }
    }
  });
}
