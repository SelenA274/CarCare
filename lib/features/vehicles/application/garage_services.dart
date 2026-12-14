import 'dart:typed_data';

import '../../../shared/files/attachment_picker.dart';
import '../../../shared/files/file_opener.dart';
import '../../../shared/files/file_store.dart';
import '../../expenses/domain/expense_repository.dart';
import '../../fuel/domain/fuel_repository.dart';
import '../../maintenance/domain/maintenance_repository.dart';
import '../domain/vehicle_repository.dart';

/// The services of the vehicle area: My Garage and the records stored under
/// each vehicle (maintenance, fuel, expenses). Created once in `main.dart`
/// and replaced by fakes in tests.
class GarageServices {
  GarageServices({
    required this.repository,
    required this.fileStore,
    required this.picker,
    required this.maintenance,
    required this.reminders,
    required this.fuel,
    required this.expenses,
    required this.fileOpener,
  }) : images = VehicleImageLoader(fileStore);

  final VehicleRepository repository;

  /// Maintenance Log records (F2).
  final MaintenanceRepository maintenance;

  /// Next-service reminders accepted after a periodic service (FR-036).
  final NextServiceReminderRepository reminders;

  /// Fuel Log refuels.
  final FuelRepository fuel;

  /// Expenses entered in the expense form.
  final ExpenseRepository expenses;

  /// Opens attachments (PDF) in an app on the device.
  final FileOpener fileOpener;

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
