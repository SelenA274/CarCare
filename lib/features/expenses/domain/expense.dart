import 'package:flutter/foundation.dart';

import '../../../shared/formatting/calendar_date.dart';
import '../../../shared/formatting/decimal_input.dart';

/// The six fixed expense categories (EXP-FR-02, master PRD §8).
enum ExpenseCategory { fuel, maintenance, insurance, licensing, tires, other }

/// The user-editable fields of an expense (EXP-FR-01).
@immutable
class ExpenseDetails {
  const ExpenseDetails({
    required this.amountAgorot,
    required this.date,
    required this.category,
    this.note,
  });

  /// Positive amount in agorot (₪ × 100).
  final int amountAgorot;

  /// Calendar date (local midnight).
  final DateTime date;
  final ExpenseCategory category;

  /// Optional short description, e.g. "Comprehensive insurance".
  final String? note;

  @override
  bool operator ==(Object other) =>
      other is ExpenseDetails &&
      other.amountAgorot == amountAgorot &&
      other.date == date &&
      other.category == category &&
      other.note == note;

  @override
  int get hashCode => Object.hash(amountAgorot, date, category, note);
}

/// An expense entered in the expense form (Expense, master PRD §11). Its
/// vehicle is the vehicle it is stored under.
@immutable
class Expense {
  const Expense({
    required this.id,
    required this.vehicleId,
    required this.details,
    this.createdAt,
  });

  final String id;
  final String vehicleId;
  final ExpenseDetails details;
  final DateTime? createdAt;

  @override
  bool operator ==(Object other) =>
      other is Expense &&
      other.id == id &&
      other.vehicleId == vehicleId &&
      other.details == details &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(id, vehicleId, details, createdAt);
}

/// Field errors of the expense form (EXP-FR-03).
enum ExpenseFieldError {
  amountRequired,
  amountInvalid,
  amountTooManyDecimals,

  /// Zero or negative (EXP-FR-03).
  amountNotPositive,
  amountTooLarge,
  dateRequired,
  categoryRequired,
  vehicleRequired,
}

/// Pure validation for the expense form. The same limits are enforced by
/// `firestore.rules`.
abstract final class ExpenseValidators {
  static const int noteMaxLength = 100;

  static ExpenseFieldError? amount(String? value) =>
      switch (Money.parse(value ?? '').error) {
        null => null,
        DecimalInputError.required => ExpenseFieldError.amountRequired,
        DecimalInputError.invalid => ExpenseFieldError.amountInvalid,
        DecimalInputError.tooManyDecimals =>
          ExpenseFieldError.amountTooManyDecimals,
        DecimalInputError.notPositive ||
        DecimalInputError.negative => ExpenseFieldError.amountNotPositive,
        DecimalInputError.tooLarge => ExpenseFieldError.amountTooLarge,
      };

  static ExpenseFieldError? date(DateTime? value) =>
      value == null ? ExpenseFieldError.dateRequired : null;

  static ExpenseFieldError? category(ExpenseCategory? value) =>
      value == null ? ExpenseFieldError.categoryRequired : null;

  static ExpenseFieldError? vehicle(String? vehicleId) =>
      vehicleId == null ? ExpenseFieldError.vehicleRequired : null;

  static ExpenseDetails buildDetails({
    required String amount,
    required DateTime date,
    required ExpenseCategory category,
    required String note,
  }) {
    final text = note.trim();
    return ExpenseDetails(
      amountAgorot: Money.parse(amount).value!,
      date: CalendarDate.dateOnly(date),
      category: category,
      note: text.isEmpty ? null : text,
    );
  }
}
