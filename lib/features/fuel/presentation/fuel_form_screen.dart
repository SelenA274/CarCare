import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/application/action_runner.dart';
import '../../../shared/formatting/calendar_date.dart';
import '../../../shared/formatting/decimal_input.dart';
import '../../../shared/presentation/data_messages.dart';
import '../../../shared/presentation/record_formats.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../../shared/widgets/result_snack_bar.dart';
import '../../vehicles/application/garage_services.dart';
import '../application/fuel_form_controller.dart';
import '../domain/fuel_record.dart';
import '../domain/fuel_validators.dart';

/// SCR-08 refuelling form (FUEL-FR-01 … 03): liters, amount paid, odometer
/// and "Full tank" (on by default). Edit mode also offers delete.
///
/// Closes only after the server confirmed the save or deletion; a failure
/// keeps every value for retry (FUEL-FR-10).
class FuelFormScreen extends StatefulWidget {
  const FuelFormScreen({
    super.key,
    required this.services,
    required this.ownerId,
    required this.vehicleId,
    required this.vehicleName,
    this.record,
  });

  final GarageServices services;
  final String ownerId;
  final String vehicleId;
  final String vehicleName;
  final FuelRecord? record;

  /// Completes with `true` after a save, `false` after a deletion, `null`
  /// when the user left.
  static Route<bool> route({
    required GarageServices services,
    required String ownerId,
    required String vehicleId,
    required String vehicleName,
    FuelRecord? record,
  }) => MaterialPageRoute<bool>(
    builder: (_) => FuelFormScreen(
      services: services,
      ownerId: ownerId,
      vehicleId: vehicleId,
      vehicleName: vehicleName,
      record: record,
    ),
  );

  @override
  State<FuelFormScreen> createState() => _FuelFormScreenState();
}

class _FuelFormScreenState extends State<FuelFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final FuelFormController _controller = FuelFormController(
    repository: widget.services.fuel,
    ownerId: widget.ownerId,
    vehicleId: widget.vehicleId,
    existing: widget.record,
  );
  final ActionRunner _deleting = ActionRunner();

  late final FuelDetails? _initial = widget.record?.details;
  late DateTime? _date = _initial?.date ?? CalendarDate.today();
  late final _liters = TextEditingController(
    text: _initial == null
        ? null
        : FuelValidators.litersInputText(_initial.liters),
  );
  late final _amount = TextEditingController(
    text: _initial == null ? null : Money.toInputText(_initial.amountAgorot),
  );
  late final _odometer = TextEditingController(
    text: _initial?.odometerKm.toString(),
  );
  late bool _fullTank = _initial?.fullTank ?? true;

  @override
  void dispose() {
    _controller.dispose();
    _deleting.dispose();
    _liters.dispose();
    _amount.dispose();
    _odometer.dispose();
    super.dispose();
  }

  bool get _busy => _controller.isSaving || _deleting.isBusy;

  Future<void> _save() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final details = FuelValidators.buildDetails(
      date: _date!,
      liters: _liters.text,
      amount: _amount.text,
      odometer: _odometer.text,
      fullTank: _fullTank,
    );
    var outcome = await _controller.save(details);
    if (outcome is FuelNeedsDecreaseConfirmation) {
      if (!mounted) return;
      final confirmed = await _confirmDecrease(details, outcome.previous);
      if (!confirmed || !mounted) return;
      outcome = await _controller.save(details, confirmDecrease: true);
    }
    if (outcome is FuelSaved && mounted) Navigator.of(context).pop(true);
  }

  Future<bool> _confirmDecrease(
    FuelDetails details,
    FuelRecord previous,
  ) async {
    final l10n = AppLocalizations.of(context);
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('fuel.decreaseDialog'),
        icon: const Icon(Icons.warning_amber_rounded),
        title: Text(l10n.fuelDecreaseTitle),
        content: SingleChildScrollView(
          child: Text(
            l10n.fuelDecreaseBody(
              ltr(l10n.formatKm(details.odometerKm)),
              ltr(l10n.formatKm(previous.odometerKm)),
              l10n.formatDate(previous.date),
            ),
          ),
        ),
        actions: [
          TextButton(
            key: const Key('fuel.decreaseCorrect'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.fuelDecreaseCorrect),
          ),
          FilledButton(
            key: const Key('fuel.decreaseConfirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.fuelDecreaseConfirm),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmDestructive(
      context,
      key: const Key('fuel.deleteDialog'),
      title: l10n.fuelDeleteTitle,
      body: l10n.fuelDeleteBody,
      confirmLabel: l10n.recordDeleteConfirm,
    );
    if (!confirmed || !mounted) return;
    final deleted = await _deleting.run(
      () => widget.services.fuel.deleteRecord(
        ownerId: widget.ownerId,
        vehicleId: widget.vehicleId,
        recordId: widget.record!.id,
      ),
    );
    if (!deleted) return;
    showResultSnackBar(
      messenger,
      key: const Key('fuel.deleted'),
      message: l10n.fuelDeleted,
    );
    if (mounted) Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([_controller, _deleting]),
      builder: (context, _) => PopScope(
        canPop: !_busy,
        child: Scaffold(
          appBar: AppBar(
            title: Semantics(
              header: true,
              child: Text(
                _controller.isEditing
                    ? l10n.fuelFormEditTitle
                    : l10n.fuelFormAddTitle,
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
    String? error(FuelFieldError? e) =>
        e == null ? null : l10n.fuelFieldErrorMessage(e);
    final failure = _controller.saveFailure;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.vehicleName, style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(
          l10n.recordFormRequiredNote,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        RecordDateField(
          fieldKey: 'fuelForm.date',
          label: '${l10n.recordDateLabel} *',
          value: _date,
          enabled: !busy,
          lastDate: DateTime.now(),
          validator: (v) => error(FuelValidators.date(v)),
          onChanged: (d) => setState(() => _date = d),
        ),
        _field(
          key: const Key('fuelForm.liters'),
          controller: _liters,
          label: '${l10n.fuelLitersLabel} *',
          decimal: true,
          enabled: !busy,
          validator: (v) => error(FuelValidators.liters(v)),
        ),
        _field(
          key: const Key('fuelForm.amount'),
          controller: _amount,
          label: '${l10n.fuelAmountLabel} *',
          decimal: true,
          prefix: '\u20AA ',
          enabled: !busy,
          validator: (v) => error(FuelValidators.amount(v)),
        ),
        _field(
          key: const Key('fuelForm.odometer'),
          controller: _odometer,
          label: '${l10n.fuelOdometerLabel} *',
          decimal: false,
          enabled: !busy,
          validator: (v) => error(FuelValidators.odometer(v)),
        ),
        SwitchListTile(
          key: const Key('fuelForm.fullTank'),
          contentPadding: EdgeInsets.zero,
          value: _fullTank,
          onChanged: busy ? null : (v) => setState(() => _fullTank = v),
          title: Text(l10n.fuelFullTankLabel),
          subtitle: Text(l10n.fuelFullTankHint),
        ),
        const SizedBox(height: AppSpacing.xl),
        if (failure != null) ...[
          MessageBanner.error(
            key: const Key('fuelForm.error'),
            message: l10n.recordSaveFailed(l10n.dataFailureMessage(failure)),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (_deleting.failure != null) ...[
          MessageBanner.error(
            key: const Key('fuelForm.deleteError'),
            message: l10n.recordDeleteFailed(
              l10n.dataFailureMessage(_deleting.failure!),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        AppPrimaryButton(
          key: const Key('fuelForm.save'),
          label: l10n.recordSave,
          icon: Icons.check,
          isLoading: _controller.isSaving,
          loadingSemanticsLabel: l10n.recordSaving,
          onPressed: _deleting.isBusy ? null : _save,
        ),
        const SizedBox(height: AppSpacing.md),
        if (_controller.isEditing) ...[
          _deleting.isBusy
              ? Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: l10n.recordDeleting,
                  ),
                )
              : AppSecondaryButton(
                  key: const Key('fuelForm.delete'),
                  label: l10n.recordDelete,
                  icon: Icons.delete_outline,
                  onPressed: busy ? null : _delete,
                ),
          const SizedBox(height: AppSpacing.md),
        ],
        AppSecondaryButton(
          key: const Key('fuelForm.cancel'),
          label: l10n.commonCancel,
          onPressed: busy ? null : () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _field({
    required Key key,
    required TextEditingController controller,
    required String label,
    required bool decimal,
    required bool enabled,
    required FormFieldValidator<String> validator,
    String? prefix,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.lg),
    child: TextFormField(
      key: key,
      controller: controller,
      enabled: enabled,
      textDirection: TextDirection.ltr,
      keyboardType: decimal
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.number,
      textInputAction: TextInputAction.next,
      inputFormatters: [
        decimal
            ? FilteringTextInputFormatter.allow(RegExp(r'[-0-9.,]'))
            : FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(
          decimal ? 12 : FuelValidators.odometerMaxLength,
        ),
      ],
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      validator: validator,
      decoration: InputDecoration(labelText: label, prefixText: prefix),
    ),
  );
}

/// Localized field errors of the refuelling form.
extension FuelMessages on AppLocalizations {
  String fuelFieldErrorMessage(FuelFieldError error) => switch (error) {
    FuelFieldError.dateRequired => recordDateRequired,
    FuelFieldError.dateInFuture => recordDateInFuture,
    FuelFieldError.dateInvalid => recordDateInvalid,
    FuelFieldError.litersRequired => fuelLitersRequired,
    FuelFieldError.litersInvalid => fuelLitersInvalid,
    FuelFieldError.litersTooManyDecimals => recordAmountTooManyDecimals,
    FuelFieldError.litersNotPositive => fuelLitersNotPositive,
    FuelFieldError.litersTooLarge => fuelLitersTooLarge,
    FuelFieldError.amountRequired => fuelAmountRequired,
    FuelFieldError.amountInvalid => recordAmountInvalid,
    FuelFieldError.amountTooManyDecimals => recordAmountTooManyDecimals,
    FuelFieldError.amountNotPositive => fuelAmountNotPositive,
    FuelFieldError.amountTooLarge => recordAmountTooLarge,
    FuelFieldError.odometerRequired => fuelOdometerRequired,
    FuelFieldError.odometerInvalid => recordOdometerInvalid,
    FuelFieldError.odometerTooLarge => recordOdometerTooLarge,
  };
}
