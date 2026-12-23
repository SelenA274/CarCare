import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/application/action_runner.dart';
import '../../../shared/formatting/calendar_date.dart';
import '../../../shared/formatting/decimal_input.dart';
import '../../../shared/presentation/data_messages.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../../shared/widgets/result_snack_bar.dart';
import '../../vehicles/application/garage_controller.dart';
import '../../vehicles/application/garage_services.dart';
import '../domain/expense.dart';
import 'expense_messages.dart';

/// Opens the expense form and shows the result after the server confirmed
/// it. [vehicleId] preselects the vehicle (the dashboard's selection).
Future<void> openExpenseForm(
  BuildContext context, {
  required GarageController garage,
  required GarageServices services,
  String? vehicleId,
  Expense? expense,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final saved = await Navigator.of(context).push(
    MaterialPageRoute<bool>(
      builder: (_) => ExpenseFormScreen(
        garage: garage,
        services: services,
        initialVehicleId: vehicleId,
        expense: expense,
      ),
    ),
  );
  if (saved == true) {
    showResultSnackBar(
      messenger,
      key: const Key('expense.saved'),
      message: l10n.expenseSaved,
    );
  }
}

/// SCR-07 expense form (EXP-FR-01 … 03): positive amount in ₪, date, one of
/// the seven categories and the vehicle. Edit mode also offers delete.
///
/// Refuels and maintenance costs reach the monthly summary automatically;
/// choosing those categories shows a note, so they are not entered twice
/// (EXP-FR-07).
class ExpenseFormScreen extends StatefulWidget {
  const ExpenseFormScreen({
    super.key,
    required this.garage,
    required this.services,
    this.initialVehicleId,
    this.expense,
  });

  final GarageController garage;
  final GarageServices services;
  final String? initialVehicleId;

  /// The expense to edit, or `null` to add one.
  final Expense? expense;

  @override
  State<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends State<ExpenseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final ActionRunner _saving = ActionRunner();
  final ActionRunner _deleting = ActionRunner();

  late final ExpenseDetails? _initial = widget.expense?.details;
  late String? _vehicleId = widget.expense?.vehicleId ?? _defaultVehicle();
  late DateTime? _date = _initial?.date ?? CalendarDate.today();
  late ExpenseCategory? _category = _initial?.category;
  late final _amount = TextEditingController(
    text: _initial == null ? null : Money.toInputText(_initial.amountAgorot),
  );
  late final _note = TextEditingController(text: _initial?.note);

  /// Chosen once per vehicle and kept for every retry (no duplicates).
  final Map<String, String> _newIds = {};

  bool get _isEditing => widget.expense != null;
  bool get _busy => _saving.isBusy || _deleting.isBusy;

  String? _defaultVehicle() {
    final active = widget.garage.activeVehicles;
    final wanted = widget.initialVehicleId;
    if (wanted != null && active.any((v) => v.id == wanted)) return wanted;
    final selected = widget.garage.selectedVehicle;
    return selected?.id;
  }

  @override
  void dispose() {
    _saving.dispose();
    _deleting.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final vehicleId = _vehicleId!;
    final details = ExpenseValidators.buildDetails(
      amount: _amount.text,
      date: _date!,
      category: _category!,
      note: _note.text,
    );
    final ownerId = widget.garage.ownerId;
    final repo = widget.services.expenses;
    final id =
        widget.expense?.id ??
        _newIds.putIfAbsent(
          vehicleId,
          () => repo.newExpenseId(ownerId, vehicleId),
        );
    final saved = await _saving.run(
      () => repo.saveExpense(
        ownerId: ownerId,
        vehicleId: vehicleId,
        expenseId: id,
        isNew: !_isEditing,
        details: details,
      ),
    );
    if (saved && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmDestructive(
      context,
      key: const Key('expense.deleteDialog'),
      title: l10n.expenseDeleteTitle,
      body: l10n.expenseDeleteBody,
      confirmLabel: l10n.recordDeleteConfirm,
    );
    if (!confirmed || !mounted) return;
    final e = widget.expense!;
    final deleted = await _deleting.run(
      () => widget.services.expenses.deleteExpense(
        ownerId: widget.garage.ownerId,
        vehicleId: e.vehicleId,
        expenseId: e.id,
      ),
    );
    if (!deleted) return;
    showResultSnackBar(
      messenger,
      key: const Key('expense.deleted'),
      message: l10n.expenseDeleted,
    );
    if (mounted) Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([_saving, _deleting, widget.garage]),
      builder: (context, _) => PopScope(
        canPop: !_busy,
        child: Scaffold(
          appBar: AppBar(
            title: Semantics(
              header: true,
              child: Text(
                _isEditing
                    ? l10n.expenseFormEditTitle
                    : l10n.expenseFormAddTitle,
              ),
            ),
          ),
          body: SafeArea(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.page),
                children: [ContentWidth(child: _fields(context, l10n))],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _fields(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final busy = _busy;
    String? error(ExpenseFieldError? e) =>
        e == null ? null : l10n.expenseFieldErrorMessage(e);
    final vehicles = widget.garage.activeVehicles;
    final editedVehicle = _isEditing
        ? widget.garage.vehicleById(widget.expense!.vehicleId)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.recordFormRequiredNote,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          child: _isEditing
              // An expense stays with its vehicle; it is not moved.
              ? InputDecorator(
                  decoration: InputDecoration(
                    labelText: l10n.expenseVehicleLabel,
                    enabled: false,
                  ),
                  child: Text(editedVehicle?.displayName ?? ''),
                )
              : DropdownButtonFormField<String>(
                  key: const Key('expenseForm.vehicle'),
                  initialValue: _vehicleId,
                  isExpanded: true,
                  autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                  validator: (v) => error(ExpenseValidators.vehicle(v)),
                  decoration: InputDecoration(
                    labelText: '${l10n.expenseVehicleLabel} *',
                  ),
                  onChanged: busy
                      ? null
                      : (v) => setState(() => _vehicleId = v),
                  items: [
                    for (final v in vehicles)
                      DropdownMenuItem(
                        value: v.id,
                        child: Text(
                          '${v.displayName} (${v.details.year})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          child: TextFormField(
            key: const Key('expenseForm.amount'),
            controller: _amount,
            enabled: !busy,
            textDirection: TextDirection.ltr,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[-0-9.,]')),
              LengthLimitingTextInputFormatter(12),
            ],
            autovalidateMode: AutovalidateMode.onUserInteractionIfError,
            validator: (v) => error(ExpenseValidators.amount(v)),
            decoration: InputDecoration(
              labelText: '${l10n.expenseAmountLabel} *',
              prefixText: '\u20AA ',
            ),
          ),
        ),
        RecordDateField(
          fieldKey: 'expenseForm.date',
          label: '${l10n.recordDateLabel} *',
          value: _date,
          enabled: !busy,
          validator: (v) => error(ExpenseValidators.date(v)),
          onChanged: (d) => setState(() => _date = d),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          child: DropdownButtonFormField<ExpenseCategory>(
            key: const Key('expenseForm.category'),
            initialValue: _category,
            isExpanded: true,
            autovalidateMode: AutovalidateMode.onUserInteractionIfError,
            validator: (v) => error(ExpenseValidators.category(v)),
            decoration: InputDecoration(
              labelText: '${l10n.expenseCategoryLabel} *',
            ),
            onChanged: busy ? null : (v) => setState(() => _category = v),
            items: [
              for (final c in ExpenseCategory.values)
                DropdownMenuItem(
                  value: c,
                  child: Row(
                    children: [
                      Icon(expenseCategoryIcon(c), size: 20),
                      const SizedBox(width: AppSpacing.sm),
                      Flexible(
                        child: Text(
                          l10n.expenseCategoryName(c),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        // Costs that other logs add to the summary by themselves.
        if (switch (_category) {
              ExpenseCategory.fuel => l10n.expenseAutoFuelNote,
              ExpenseCategory.charging => l10n.expenseAutoChargingNote,
              ExpenseCategory.maintenance => l10n.expenseAutoMaintenanceNote,
              _ => null,
            }
            case final note?) ...[
          MessageBanner.info(
            key: const Key('expenseForm.autoNote'),
            message: note,
            icon: Icons.info_outline,
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        TextFormField(
          key: const Key('expenseForm.note'),
          controller: _note,
          enabled: !busy,
          // Counted as the server counts it (emoji count 2 or more), with
          // an error while typing instead of a silent cut-off.
          buildCounter: storedLengthCounter(
            _note,
            ExpenseValidators.noteMaxLength,
          ),
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (v) {
            final error = ExpenseValidators.note(v);
            return error == null ? null : l10n.expenseFieldErrorMessage(error);
          },
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: l10n.expenseNoteLabel),
        ),
        const SizedBox(height: AppSpacing.xl),
        if (_saving.failure != null) ...[
          MessageBanner.error(
            key: const Key('expenseForm.error'),
            message: l10n.recordSaveFailed(
              l10n.dataFailureMessage(_saving.failure!),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (_deleting.failure != null) ...[
          MessageBanner.error(
            key: const Key('expenseForm.deleteError'),
            message: l10n.recordDeleteFailed(
              l10n.dataFailureMessage(_deleting.failure!),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        AppPrimaryButton(
          key: const Key('expenseForm.save'),
          label: l10n.recordSave,
          icon: Icons.check,
          isLoading: _saving.isBusy,
          loadingSemanticsLabel: l10n.recordSaving,
          onPressed: _deleting.isBusy ? null : _save,
        ),
        const SizedBox(height: AppSpacing.md),
        if (_isEditing) ...[
          _deleting.isBusy
              ? Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: l10n.recordDeleting,
                  ),
                )
              : AppSecondaryButton(
                  key: const Key('expenseForm.delete'),
                  label: l10n.recordDelete,
                  icon: Icons.delete_outline,
                  onPressed: busy ? null : _delete,
                ),
          const SizedBox(height: AppSpacing.md),
        ],
        AppSecondaryButton(
          key: const Key('expenseForm.cancel'),
          label: l10n.commonCancel,
          onPressed: busy ? null : () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
