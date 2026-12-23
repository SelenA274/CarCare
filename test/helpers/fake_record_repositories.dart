import 'dart:async';
import 'dart:typed_data';

import 'package:car_care/features/account/domain/user_settings_repository.dart';
import 'package:car_care/features/expenses/domain/expense.dart';
import 'package:car_care/features/expenses/domain/expense_repository.dart';
import 'package:car_care/features/fuel/domain/charging_record.dart';
import 'package:car_care/features/fuel/domain/charging_repository.dart';
import 'package:car_care/features/fuel/domain/fuel_record.dart';
import 'package:car_care/features/fuel/domain/fuel_repository.dart';
import 'package:car_care/features/maintenance/domain/maintenance_record.dart';
import 'package:car_care/features/maintenance/domain/maintenance_repository.dart';
import 'package:car_care/features/reminders/domain/reminder.dart';
import 'package:car_care/features/reminders/domain/reminder_repository.dart';
import 'package:car_care/shared/data/data_failure.dart';
import 'package:car_care/shared/files/attachment.dart';
import 'package:car_care/shared/files/file_opener.dart';

/// In-memory records of one kind, per `owner/vehicle`, with live updates
/// and configurable failures, like the Firestore store (server-confirmed
/// writes, edits update the same record, deletes are idempotent).
class FakeRecordTable<T> {
  FakeRecordTable(this.prefix);

  final String prefix;
  final Map<String, Map<String, T>> _rows = {};
  final StreamController<void> _changes = StreamController.broadcast();
  int _nextId = 1;

  DataFailure? watchFailure;
  DataFailure? saveFailure;
  DataFailure? deleteFailure;

  /// When set, every write waits for it before finishing.
  Completer<void>? gate;

  int saveCalls = 0;
  int deleteCalls = 0;

  static String _key(String ownerId, String vehicleId) => '$ownerId/$vehicleId';

  Map<String, T> of(String ownerId, String vehicleId) =>
      _rows.putIfAbsent(_key(ownerId, vehicleId), () => {});

  Stream<List<T>> watch(String ownerId, String vehicleId) async* {
    if (watchFailure != null) throw DataException(watchFailure!);
    yield of(ownerId, vehicleId).values.toList();
    await for (final _ in _changes.stream) {
      yield of(ownerId, vehicleId).values.toList();
    }
  }

  String newId() => '$prefix-${_nextId++}';

  Future<void> save(
    String ownerId,
    String vehicleId,
    String id,
    bool isNew,
    T Function(T? existing) build,
  ) async {
    saveCalls++;
    await gate?.future;
    if (saveFailure != null) throw DataException(saveFailure!);
    final rows = of(ownerId, vehicleId);
    final existing = rows[id];
    if (!isNew && existing == null) {
      throw const DataException(DataFailure.notFound);
    }
    rows[id] = build(existing);
    _changes.add(null);
  }

  Future<void> delete(String ownerId, String vehicleId, String id) async {
    deleteCalls++;
    await gate?.future;
    if (deleteFailure != null) throw DataException(deleteFailure!);
    of(ownerId, vehicleId).remove(id);
    _changes.add(null);
  }

  void seed(String ownerId, String vehicleId, String id, T row) {
    of(ownerId, vehicleId)[id] = row;
    _changes.add(null);
  }
}

/// In-memory [MaintenanceRepository].
///
/// Like the Firestore repository, deleting a record or changing it to a
/// type other than periodic service also removes its next-service reminder
/// from [reminders].
class FakeMaintenanceRepository implements MaintenanceRepository {
  FakeMaintenanceRepository({this.reminders});

  final FakeReminderRepository? reminders;
  final FakeRecordTable<MaintenanceRecord> table = FakeRecordTable(
    'maintenance',
  );
  DateTime Function() clock = DateTime.now;

  List<MaintenanceRecord> records(String ownerId, String vehicleId) =>
      table.of(ownerId, vehicleId).values.toList();

  void seed(String ownerId, MaintenanceRecord record) =>
      table.seed(ownerId, record.vehicleId, record.id, record);

  @override
  Stream<List<MaintenanceRecord>> watchRecords(
    String ownerId,
    String vehicleId,
  ) => table.watch(ownerId, vehicleId);

  @override
  String newRecordId(String ownerId, String vehicleId) => table.newId();

  @override
  Future<void> saveRecord({
    required String ownerId,
    required String vehicleId,
    required String recordId,
    required bool isNew,
    required MaintenanceDetails details,
    required MaintenanceAttachment? attachment,
  }) async {
    await table.save(
      ownerId,
      vehicleId,
      recordId,
      isNew,
      (existing) => MaintenanceRecord(
        id: recordId,
        vehicleId: vehicleId,
        details: details,
        source: existing?.source ?? MaintenanceSource.manual,
        invoiceId: existing?.invoiceId,
        attachment: attachment,
        createdAt: existing?.createdAt ?? clock(),
      ),
    );
    if (details.type != MaintenanceEventType.periodicService) {
      reminders?.reminders.remove(recordId);
    }
  }

  @override
  Future<void> deleteRecord({
    required String ownerId,
    required String vehicleId,
    required String recordId,
  }) async {
    await table.delete(ownerId, vehicleId, recordId);
    reminders?.reminders.remove(recordId);
  }
}

/// A next-service reminder saved through [FakeReminderRepository].
typedef SavedReminder = ({
  String ownerId,
  String vehicleId,
  String recordId,
  DateTime dueDate,
});

/// In-memory [NextServiceReminderRepository].
/// In-memory [ReminderRepository].
///
/// [reminders] keeps the next-service suggestions saved through
/// [saveNextServiceReminder], by record id, as before F6; [stored] holds
/// the reminders served by [watchReminders] (seed it with [seed]).
class FakeReminderRepository implements ReminderRepository {
  final Map<String, SavedReminder> reminders = {};
  DataFailure? failure;
  int calls = 0;

  /// Reminders by `ownerId/vehicleId`, then by reminder id.
  final Map<String, Map<String, Reminder>> stored = {};
  final Map<String, StreamController<List<Reminder>>> _controllers = {};

  /// Vehicles passed to [syncVehicleDateReminders].
  final List<String> syncedVehicles = [];

  /// Makes [watchReminders] fail.
  DataFailure? watchFailure;

  /// What [syncVehicleDateReminders] returns.
  bool syncResult = true;

  /// Records saved by [completeWithMaintenance], by record id.
  final Map<String, MaintenanceDetails> completedRecords = {};

  /// Called with each record saved by [completeWithMaintenance] (tests
  /// link it to a [FakeMaintenanceRepository]).
  void Function(String ownerId, MaintenanceRecord record)? onRecordSaved;

  String _key(String ownerId, String vehicleId) => '$ownerId/$vehicleId';

  Map<String, Reminder> _of(String ownerId, String vehicleId) =>
      stored.putIfAbsent(_key(ownerId, vehicleId), () => {});

  void seed(String ownerId, Reminder reminder) {
    _of(ownerId, reminder.vehicleId)[reminder.id] = reminder;
    _emit(ownerId, reminder.vehicleId);
  }

  void _emit(String ownerId, String vehicleId) {
    _controllers[_key(ownerId, vehicleId)]?.add(
      List.unmodifiable(_of(ownerId, vehicleId).values),
    );
  }

  void _check() {
    calls++;
    if (failure != null) throw DataException(failure!);
  }

  Reminder _require(String ownerId, String vehicleId, String reminderId) {
    final r = _of(ownerId, vehicleId)[reminderId];
    if (r == null) throw const DataException(DataFailure.notFound);
    return r;
  }

  void _put(
    String ownerId,
    Reminder r,
    ReminderStatus status, {
    String? completedRecordId,
  }) {
    _of(ownerId, r.vehicleId)[r.id] = Reminder(
      id: r.id,
      vehicleId: r.vehicleId,
      type: r.type,
      dueDate: r.dueDate,
      status: status,
      sourceId: r.sourceId,
      completedRecordId: completedRecordId ?? r.completedRecordId,
    );
    _emit(ownerId, r.vehicleId);
  }

  @override
  Future<void> saveNextServiceReminder({
    required String ownerId,
    required String vehicleId,
    required String recordId,
    required DateTime dueDate,
  }) async {
    _check();
    reminders[recordId] = (
      ownerId: ownerId,
      vehicleId: vehicleId,
      recordId: recordId,
      dueDate: dueDate,
    );
    // Also listed, like the Firestore document.
    seed(
      ownerId,
      Reminder(
        id: ReminderIds.nextService(recordId),
        vehicleId: vehicleId,
        type: ReminderType.nextService,
        dueDate: DateTime(dueDate.year, dueDate.month, dueDate.day),
        status: ReminderStatus.active,
        sourceId: recordId,
      ),
    );
  }

  @override
  Stream<List<Reminder>> watchReminders(String ownerId, String vehicleId) {
    final controller = _controllers.putIfAbsent(
      _key(ownerId, vehicleId),
      () => StreamController<List<Reminder>>.broadcast(),
    );
    return Stream.multi((sink) {
      if (watchFailure != null) {
        sink
          ..addError(DataException(watchFailure!))
          ..close();
        return;
      }
      sink.add(List.unmodifiable(_of(ownerId, vehicleId).values));
      final sub = controller.stream.listen(sink.add);
      sink.onCancel = sub.cancel;
    });
  }

  @override
  Future<void> setEnabled({
    required String ownerId,
    required String vehicleId,
    required String reminderId,
    required bool enabled,
  }) async {
    _check();
    final r = _require(ownerId, vehicleId, reminderId);
    final target = enabled ? ReminderStatus.active : ReminderStatus.cancelled;
    if (r.status == target) return;
    if (enabled ? !r.canEnable : !r.canDisable) {
      throw const DataException(DataFailure.notAllowedInCurrentState);
    }
    _put(ownerId, r, target);
  }

  @override
  Future<void> complete({
    required String ownerId,
    required String vehicleId,
    required String reminderId,
  }) async {
    _check();
    final r = _require(ownerId, vehicleId, reminderId);
    if (!r.isFromVehicleDate) {
      throw const DataException(DataFailure.notAllowedInCurrentState);
    }
    if (r.status == ReminderStatus.completed) return;
    if (!r.canComplete) {
      throw const DataException(DataFailure.notAllowedInCurrentState);
    }
    _put(ownerId, r, ReminderStatus.completed);
  }

  @override
  Future<void> completeWithMaintenance({
    required String ownerId,
    required String vehicleId,
    required String reminderId,
    required String recordId,
    required MaintenanceDetails details,
    MaintenanceAttachment? attachment,
  }) async {
    _check();
    final r = _require(ownerId, vehicleId, reminderId);
    if (r.status == ReminderStatus.completed &&
        r.completedRecordId == recordId) {
      return;
    }
    if (r.isFromVehicleDate || !r.canComplete) {
      throw const DataException(DataFailure.notAllowedInCurrentState);
    }
    completedRecords[recordId] = details;
    onRecordSaved?.call(
      ownerId,
      MaintenanceRecord(
        id: recordId,
        vehicleId: vehicleId,
        details: details,
        attachment: attachment,
      ),
    );
    _put(ownerId, r, ReminderStatus.completed, completedRecordId: recordId);
  }

  @override
  Future<bool> syncVehicleDateReminders({
    required String ownerId,
    required String vehicleId,
  }) async {
    _check();
    syncedVehicles.add(vehicleId);
    return syncResult;
  }
}

/// In-memory [FuelRepository].
class FakeFuelRepository implements FuelRepository {
  final FakeRecordTable<FuelRecord> table = FakeRecordTable('fuel');
  DateTime Function() clock = DateTime.now;

  List<FuelRecord> records(String ownerId, String vehicleId) =>
      table.of(ownerId, vehicleId).values.toList();

  void seed(String ownerId, FuelRecord record) =>
      table.seed(ownerId, record.vehicleId, record.id, record);

  @override
  Stream<List<FuelRecord>> watchRecords(String ownerId, String vehicleId) =>
      table.watch(ownerId, vehicleId);

  @override
  String newRecordId(String ownerId, String vehicleId) => table.newId();

  @override
  Future<void> saveRecord({
    required String ownerId,
    required String vehicleId,
    required String recordId,
    required bool isNew,
    required FuelDetails details,
  }) => table.save(
    ownerId,
    vehicleId,
    recordId,
    isNew,
    (existing) => FuelRecord(
      id: recordId,
      vehicleId: vehicleId,
      details: details,
      createdAt: existing?.createdAt ?? clock(),
    ),
  );

  @override
  Future<void> deleteRecord({
    required String ownerId,
    required String vehicleId,
    required String recordId,
  }) => table.delete(ownerId, vehicleId, recordId);
}

/// In-memory [ChargingRepository].
class FakeChargingRepository implements ChargingRepository {
  final FakeRecordTable<ChargingRecord> table = FakeRecordTable('charging');
  DateTime Function() clock = DateTime.now;

  List<ChargingRecord> records(String ownerId, String vehicleId) =>
      table.of(ownerId, vehicleId).values.toList();

  void seed(String ownerId, ChargingRecord record) =>
      table.seed(ownerId, record.vehicleId, record.id, record);

  @override
  Stream<List<ChargingRecord>> watchRecords(String ownerId, String vehicleId) =>
      table.watch(ownerId, vehicleId);

  @override
  String newRecordId(String ownerId, String vehicleId) => table.newId();

  @override
  Future<void> saveRecord({
    required String ownerId,
    required String vehicleId,
    required String recordId,
    required bool isNew,
    required ChargingDetails details,
  }) => table.save(
    ownerId,
    vehicleId,
    recordId,
    isNew,
    (existing) => ChargingRecord(
      id: recordId,
      vehicleId: vehicleId,
      details: details,
      createdAt: existing?.createdAt ?? clock(),
    ),
  );

  @override
  Future<void> deleteRecord({
    required String ownerId,
    required String vehicleId,
    required String recordId,
  }) => table.delete(ownerId, vehicleId, recordId);
}

/// In-memory [UserSettingsRepository].
class FakeUserSettings implements UserSettingsRepository {
  FakeUserSettings({this.homeTariff});

  int? homeTariff;
  DataFailure? fetchFailure;
  DataFailure? saveFailure;
  int saveCalls = 0;

  @override
  Future<int?> fetchHomeTariff(String ownerId) async {
    if (fetchFailure != null) throw DataException(fetchFailure!);
    return homeTariff;
  }

  @override
  Future<void> saveHomeTariff(String ownerId, int? tariff) async {
    saveCalls++;
    if (saveFailure != null) throw DataException(saveFailure!);
    homeTariff = tariff;
  }
}

/// In-memory [ExpenseRepository].
class FakeExpenseRepository implements ExpenseRepository {
  final FakeRecordTable<Expense> table = FakeRecordTable('expense');
  DateTime Function() clock = DateTime.now;

  List<Expense> expenses(String ownerId, String vehicleId) =>
      table.of(ownerId, vehicleId).values.toList();

  void seed(String ownerId, Expense expense) =>
      table.seed(ownerId, expense.vehicleId, expense.id, expense);

  @override
  Stream<List<Expense>> watchExpenses(String ownerId, String vehicleId) =>
      table.watch(ownerId, vehicleId);

  @override
  String newExpenseId(String ownerId, String vehicleId) => table.newId();

  @override
  Future<void> saveExpense({
    required String ownerId,
    required String vehicleId,
    required String expenseId,
    required bool isNew,
    required ExpenseDetails details,
  }) => table.save(
    ownerId,
    vehicleId,
    expenseId,
    isNew,
    (existing) => Expense(
      id: expenseId,
      vehicleId: vehicleId,
      details: details,
      createdAt: existing?.createdAt ?? clock(),
    ),
  );

  @override
  Future<void> deleteExpense({
    required String ownerId,
    required String vehicleId,
    required String expenseId,
  }) => table.delete(ownerId, vehicleId, expenseId);
}

/// [FileOpener] that records what was opened.
class FakeFileOpener implements FileOpener {
  final List<AttachmentType> opened = [];
  DataFailure? failure;

  @override
  Future<void> open(Uint8List bytes, AttachmentType type) async {
    if (failure != null) throw DataException(failure!);
    opened.add(type);
  }
}
