import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/cost_ledger.dart';
import '../domain/expense.dart';

/// Localized text for expenses (NFR-17).
extension ExpenseMessages on AppLocalizations {
  String expenseCategoryName(ExpenseCategory category) => switch (category) {
    ExpenseCategory.fuel => expenseCategoryFuel,
    ExpenseCategory.charging => expenseCategoryCharging,
    ExpenseCategory.maintenance => expenseCategoryMaintenance,
    ExpenseCategory.insurance => expenseCategoryInsurance,
    ExpenseCategory.licensing => expenseCategoryLicensing,
    ExpenseCategory.tires => expenseCategoryTires,
    ExpenseCategory.other => expenseCategoryOther,
  };

  String costSourceLabel(CostSource source) => switch (source) {
    CostSource.expense => expensesSourceManual,
    CostSource.fuel => expensesSourceFuel,
    CostSource.charging => expensesSourceCharging,
    CostSource.maintenance => expensesSourceMaintenance,
  };

  String expenseFieldErrorMessage(ExpenseFieldError error) => switch (error) {
    ExpenseFieldError.amountRequired => expenseAmountRequired,
    ExpenseFieldError.amountInvalid => recordAmountInvalid,
    ExpenseFieldError.amountTooManyDecimals => recordAmountTooManyDecimals,
    ExpenseFieldError.amountNotPositive => expenseAmountNotPositive,
    ExpenseFieldError.amountTooLarge => recordAmountTooLarge,
    ExpenseFieldError.dateRequired => recordDateRequired,
    ExpenseFieldError.dateInvalid => recordDateInvalid,
    ExpenseFieldError.categoryRequired => expenseCategoryRequired,
    ExpenseFieldError.noteTooLong => recordTextTooLong(
      ExpenseValidators.noteMaxLength,
    ),
    ExpenseFieldError.vehicleRequired => expenseVehicleRequired,
  };
}

IconData expenseCategoryIcon(ExpenseCategory category) => switch (category) {
  ExpenseCategory.fuel => Icons.local_gas_station_outlined,
  ExpenseCategory.charging => Icons.ev_station_outlined,
  ExpenseCategory.maintenance => Icons.build_circle_outlined,
  ExpenseCategory.insurance => Icons.verified_user_outlined,
  ExpenseCategory.licensing => Icons.badge_outlined,
  ExpenseCategory.tires => Icons.tire_repair_outlined,
  ExpenseCategory.other => Icons.more_horiz,
};
