import 'expense.dart';

/// Stores expenses entered in the expense form
/// (`users/{uid}/vehicles/{vehicleId}/expenses/{expenseId}`).
///
/// Every write completes only after the server confirmed it and fails with
/// a `DataException` otherwise (EXP-FR-10). Expenses can be added or
/// changed only while the vehicle is active.
abstract interface class ExpenseRepository {
  /// The vehicle's expenses, live, in no particular order.
  Stream<List<Expense>> watchExpenses(String ownerId, String vehicleId);

  /// A new expense id, kept by the form for every retry (NFR-09).
  String newExpenseId(String ownerId, String vehicleId);

  Future<void> saveExpense({
    required String ownerId,
    required String vehicleId,
    required String expenseId,
    required bool isNew,
    required ExpenseDetails details,
  });

  Future<void> deleteExpense({
    required String ownerId,
    required String vehicleId,
    required String expenseId,
  });
}
