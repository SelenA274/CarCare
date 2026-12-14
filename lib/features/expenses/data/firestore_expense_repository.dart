import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../shared/data/vehicle_record_store.dart';
import '../../../shared/formatting/calendar_date.dart';
import '../domain/expense.dart';
import '../domain/expense_repository.dart';

/// Firestore field names of an expense.
abstract final class ExpenseFields {
  static const amountAgorot = 'amountAgorot';
  static const date = 'date';
  static const category = 'category';
  static const note = 'note';

  /// Always `ILS` (EXP §9.1: ₪ only).
  static const currency = 'currency';
}

/// Converts expenses to and from Firestore maps. Pure, unit-tested.
abstract final class ExpenseMapper {
  static Map<String, Object?> toMap(ExpenseDetails d) => {
    ExpenseFields.amountAgorot: d.amountAgorot,
    ExpenseFields.date: CalendarDate.format(d.date),
    ExpenseFields.category: d.category.name,
    ExpenseFields.note: d.note,
    ExpenseFields.currency: 'ILS',
  };

  /// `null` when the document is not a valid expense.
  static Expense? fromMap(String id, Map<String, dynamic> data) {
    final amount = data[ExpenseFields.amountAgorot];
    final date = CalendarDate.parse(data[ExpenseFields.date]);
    ExpenseCategory? category;
    for (final c in ExpenseCategory.values) {
      if (c.name == data[ExpenseFields.category]) category = c;
    }
    if (amount is! num || date == null || category == null) return null;
    final vehicleId = data[VehicleRecordStore.vehicleIdField];
    return Expense(
      id: id,
      vehicleId: vehicleId is String ? vehicleId : '',
      details: ExpenseDetails(
        amountAgorot: amount.toInt(),
        date: date,
        category: category,
        note: data[ExpenseFields.note] as String?,
      ),
      createdAt: (data[VehicleRecordStore.createdAtField] as Timestamp?)
          ?.toDate(),
    );
  }
}

/// [ExpenseRepository] backed by Cloud Firestore.
class FirestoreExpenseRepository implements ExpenseRepository {
  FirestoreExpenseRepository({FirebaseFirestore? firestore})
    : _store = VehicleRecordStore(firestore: firestore, collection: collection);

  static const String collection = 'expenses';

  final VehicleRecordStore _store;

  @override
  Stream<List<Expense>> watchExpenses(String ownerId, String vehicleId) =>
      _store.watch(ownerId, vehicleId, ExpenseMapper.fromMap);

  @override
  String newExpenseId(String ownerId, String vehicleId) =>
      _store.newId(ownerId, vehicleId);

  @override
  Future<void> saveExpense({
    required String ownerId,
    required String vehicleId,
    required String expenseId,
    required bool isNew,
    required ExpenseDetails details,
  }) => _store.save(
    ownerId: ownerId,
    vehicleId: vehicleId,
    recordId: expenseId,
    isNew: isNew,
    fields: ExpenseMapper.toMap(details),
  );

  @override
  Future<void> deleteExpense({
    required String ownerId,
    required String vehicleId,
    required String expenseId,
  }) => _store.delete(
    ownerId: ownerId,
    vehicleId: vehicleId,
    recordId: expenseId,
  );
}
