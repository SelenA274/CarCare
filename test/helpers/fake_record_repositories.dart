import 'dart:async';
import 'dart:typed_data';

import 'package:car_care/features/expenses/domain/expense.dart';
import 'package:car_care/features/expenses/domain/expense_repository.dart';
import 'package:car_care/features/fuel/domain/fuel_record.dart';
import 'package:car_care/features/fuel/domain/fuel_repository.dart';
import 'package:car_care/features/maintenance/domain/maintenance_record.dart';
import 'package:car_care/features/maintenance/domain/maintenance_repository.dart';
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
class FakeReminderRepository implements NextServiceReminderRepository {
  final Map<String, SavedReminder> reminders = {};
  DataFailure? failure;
  int calls = 0;

  @override
  Future<void> saveNextServiceReminder({
    required String ownerId,
    required String vehicleId,
    required String recordId,
    required DateTime dueDate,
  }) async {
    calls++;
    if (failure != null) throw DataException(failure!);
    reminders[recordId] = (
      ownerId: ownerId,
      vehicleId: vehicleId,
      recordId: recordId,
      dueDate: dueDate,
    );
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
