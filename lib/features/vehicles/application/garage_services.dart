import 'dart:typed_data';

import '../../../shared/files/attachment_picker.dart';
import '../../../shared/files/file_opener.dart';
import '../../../shared/files/file_store.dart';
import '../../account/application/account_deletion.dart';
import '../../account/domain/user_settings_repository.dart';
import '../../assistant/domain/assistant.dart';
import '../../expenses/domain/expense_repository.dart';
import '../../find_my_car/application/find_my_car_services.dart';
import '../../fuel/domain/charging_repository.dart';
import '../../fuel/domain/fuel_repository.dart';
import '../../garage_finder/application/garage_finder_controller.dart';
import '../../invoices/application/invoice_scan_controller.dart';
import '../../invoices/domain/invoice_repository.dart';
import '../../maintenance/domain/maintenance_repository.dart';
import '../../reminders/application/reminder_notifier.dart';
import '../../reminders/domain/reminder_repository.dart';
import '../../station_finder/application/station_finder_controller.dart';
import '../domain/vehicle_repository.dart';

/// The services of the vehicle area: My Garage and the records stored under
/// each vehicle (maintenance, fuel, charging, expenses, scanned invoices). Created
/// once in `main.dart` and replaced by fakes in tests.
class GarageServices {
  GarageServices({
    required this.repository,
    required this.fileStore,
    required this.picker,
    required this.maintenance,
    required this.reminders,
    required this.fuel,
    required this.charging,
    required this.expenses,
    required this.settings,
    required this.fileOpener,
    required this.garageFinder,
    required this.stationFinder,
    this.invoices,
    this.invoiceScanning,
    this.assistant,
    this.notifications,
    this.userRecord,
    this.findMyCar,
  }) : images = VehicleImageLoader(fileStore);

  final VehicleRepository repository;

  /// Maintenance Log records (F2).
  final MaintenanceRepository maintenance;

  /// Service Reminders (F6): the insurance, licence and next-service
  /// reminders of each vehicle, including the next-service suggestion
  /// accepted after a periodic service (FR-036).
  final ReminderRepository reminders;

  /// Fuel & Charging Log: refuels.
  final FuelRepository fuel;

  /// Fuel & Charging Log: charges.
  final ChargingRepository charging;

  /// Expenses entered in the expense form.
  final ExpenseRepository expenses;

  /// The user's settings: the home electricity tariff (FR-039).
  final UserSettingsRepository settings;

  /// Opens attachments (PDF) in an app on the device.
  final FileOpener fileOpener;

  /// Garages and vehicle test centres (GRF).
  final GarageFinderServices garageFinder;

  /// Fuel stations and charging sites (FSF).
  final StationFinderServices stationFinder;

  /// Stored invoices, to show the original invoice of a record created
  /// from one (MNT US03 AC4). Independent of [invoiceScanning], so the
  /// invoice can be viewed even when this build has no AI service.
  final InvoiceRepository? invoices;

  /// Invoice scanning (INV). `null` when this build has no AI service:
  /// the scan entry point is then not shown.
  final InvoiceScanServices? invoiceScanning;

  /// The AI Assistant and History Analysis (SCR-10). `null` when this
  /// build has no AI service: the entry point is then not shown.
  final CarAssistant? assistant;

  /// The device's reminder notifications (REM-FR-03). `null` when this
  /// build has none (tests): reminders are then shown in the app only.
  final ReminderNotifier? notifications;

  /// The user's own record, deleted with the account (FR-005). Without it
  /// account deletion is not offered.
  final UserRecordStore? userRecord;

  /// Find My Car (FMC): the parking spot on Home. `null` when this build
  /// has none (tests): Home is then unchanged.
  final FindMyCarServices? findMyCar;

  /// `null` when file storage is not configured in this build: images are
  /// then not offered, and no upload is ever reported as successful.
  final FileStore? fileStore;
  final AttachmentPicker picker;
  final VehicleImageLoader images;
}

/// Loads private vehicle images as bytes and keeps the most recent ones in
/// memory, so screens do not download the same image again. Nothing is
/// written to disk and no public URL is created.
class VehicleImageLoader {
  VehicleImageLoader(this._fileStore);

  final FileStore? _fileStore;
  final Map<String, Future<Uint8List>> _cache = {};

  static const int _maxEntries = 20;

  bool get isAvailable => _fileStore != null;

  /// The image at [path]. A failed load is not cached, so it can be retried.
  Future<Uint8List> load(String path) {
    final fileStore = _fileStore;
    if (fileStore == null) {
      return Future.error(StateError('File storage is not configured'));
    }
    final cached = _cache.remove(path);
    if (cached != null) return _cache[path] = cached; // most recent last
    final future = fileStore.download(path);
    _cache[path] = future;
    future.catchError((Object _) {
      if (identical(_cache[path], future)) _cache.remove(path);
      return Uint8List(0);
    });
    while (_cache.length > _maxEntries) {
      _cache.remove(_cache.keys.first);
    }
    return future;
  }

  /// Forgets every cached image (sign-out).
  void clear() => _cache.clear();
}
