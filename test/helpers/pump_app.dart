import 'package:car_care/features/account/application/account_deletion.dart';
import 'package:car_care/app/app.dart';
import 'package:car_care/app/appearance/language_preference.dart';
import 'package:car_care/app/appearance/theme_preference.dart';
import 'package:car_care/features/assistant/domain/assistant.dart';
import 'package:car_care/features/find_my_car/application/find_my_car_services.dart';
import 'package:car_care/features/garage_finder/application/garage_finder_controller.dart';
import 'package:car_care/features/invoices/application/invoice_scan_controller.dart';
import 'package:car_care/features/invoices/domain/invoice_repository.dart';
import 'package:car_care/features/reminders/application/reminder_notifier.dart';
import 'package:car_care/features/station_finder/application/station_finder_controller.dart';
import 'package:car_care/features/vehicles/application/garage_services.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_auth_repository.dart';
import 'fake_files.dart';
import 'fake_garage_finder.dart';
import 'fake_record_repositories.dart';
import 'fake_station_finder.dart';
import 'fake_vehicle_repository.dart';

/// Logical phone sizes used by the responsive tests.
abstract final class PhoneSizes {
  /// iPhone SE (1st gen) / small Android.
  static const Size small = Size(320, 568);

  /// Typical modern phone (default for tests).
  static const Size standard = Size(390, 844);

  /// Large phone (e.g. Pixel 8 Pro / iPhone Pro Max).
  static const Size large = Size(430, 932);
}

/// [GarageServices] backed by in-memory fakes.
GarageServices fakeGarageServices({
  FakeVehicleRepository? vehicles,
  FakeFileStore? fileStore,
  bool withFileStore = true,
  FakeAttachmentPicker? picker,
  FakeMaintenanceRepository? maintenance,
  FakeReminderRepository? reminders,
  FakeFuelRepository? fuel,
  FakeChargingRepository? charging,
  FakeUserSettings? settings,
  FakeExpenseRepository? expenses,
  FakeFileOpener? fileOpener,
  InvoiceScanServices? invoiceScanning,
  InvoiceRepository? invoices,
  CarAssistant? assistant,
  ReminderNotifier? notifications,
  UserRecordStore? userRecord,
  GarageFinderServices? garageFinder,
  StationFinderServices? stationFinder,
  FindMyCarServices? findMyCar,
}) {
  final reminderRepository = reminders ?? FakeReminderRepository();
  return GarageServices(
    repository: vehicles ?? FakeVehicleRepository(),
    fileStore: withFileStore ? (fileStore ?? FakeFileStore()) : null,
    picker: picker ?? FakeAttachmentPicker(),
    maintenance:
        maintenance ?? FakeMaintenanceRepository(reminders: reminderRepository),
    reminders: reminderRepository,
    fuel: fuel ?? FakeFuelRepository(),
    charging: charging ?? FakeChargingRepository(),
    settings: settings ?? FakeUserSettings(),
    expenses: expenses ?? FakeExpenseRepository(),
    fileOpener: fileOpener ?? FakeFileOpener(),
    garageFinder: garageFinder ?? fakeGarageFinder(),
    stationFinder: stationFinder ?? fakeStationFinder(),
    invoices: invoices ?? invoiceScanning?.invoices,
    invoiceScanning: invoiceScanning,
    assistant: assistant,
    notifications: notifications,
    userRecord: userRecord,
    findMyCar: findMyCar,
  );
}

/// Pumps the full [CarCareApp] with fake repositories and settles.
Future<void> pumpCarCareApp(
  WidgetTester tester, {
  required FakeAuthRepository repository,
  GarageServices? garageServices,
  Locale locale = CarCareApp.defaultLocale,
  ThemePreference theme = ThemePreference.light,
  ThemeController? themeController,
  LanguageController? languageController,
  Size size = PhoneSizes.standard,
  double textScale = 1,

  /// `false` while something keeps a progress indicator running: a few
  /// frames are pumped instead of settling.
  bool settle = true,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  await tester.pumpWidget(
    CarCareApp(
      authRepository: repository,
      garageServices: garageServices ?? fakeGarageServices(),
      locale: locale,
      themeController:
          themeController ??
          ThemeController(InMemoryThemePreferenceStore(theme)),
      languageController: languageController,
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }
}

/// The localized strings for [locale], to assert on real resource text
/// instead of duplicated literals.
Future<AppLocalizations> l10nFor(Locale locale) =>
    AppLocalizations.delegate.load(locale);
