import 'package:flutter/material.dart';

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
import '../../account/presentation/home_tariff_dialog.dart';
import '../../vehicles/application/garage_services.dart';
import '../../vehicles/domain/vehicle.dart';
import '../application/charging_form_controller.dart';
import '../domain/charging_record.dart';
import '../domain/charging_validators.dart';
import '../domain/home_tariff.dart';
import 'energy_form_parts.dart';

/// SCR-08 charging form (W-08b, FUEL-FR-12 … 16): date and time, energy,
/// location, cost, odometer and battery level. Edit mode also offers
/// delete.
///
/// A home charge is priced with the home tariff; without one the user sets
/// it here or enters the amount. Closes only after the server confirmed the
/// save or deletion; a failure keeps every value for retry (FUEL-FR-10).
class ChargingFormScreen extends StatefulWidget {
  const ChargingFormScreen({
    super.key,
    required this.services,
    required this.ownerId,
    required this.vehicle,
    this.record,
  });

  final GarageServices services;
  final String ownerId;
  final Vehicle vehicle;
  final ChargingRecord? record;

  /// Completes with `true` after a save, `false` after a deletion, `null`
  /// when the user left.
  static Route<bool> route({
    required GarageServices services,
    required String ownerId,
    required Vehicle vehicle,
    ChargingRecord? record,
  }) => MaterialPageRoute<bool>(
    builder: (_) => ChargingFormScreen(
      services: services,
      ownerId: ownerId,
      vehicle: vehicle,
      record: record,
    ),
  );

  @override
  State<ChargingFormScreen> createState() => _ChargingFormScreenState();
}

class _ChargingFormScreenState extends State<ChargingFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final ChargingFormController _controller = ChargingFormController(
    repository: widget.services.charging,
    fuel: widget.services.fuel,
    settings: widget.services.settings,
    ownerId: widget.ownerId,
    vehicleId: widget.vehicle.id,
    existing: widget.record,
  );
  final ActionRunner _deleting = ActionRunner();

  late final ChargingDetails? _initial = widget.record?.details;
  late DateTime? _date = _initial?.date ?? CalendarDate.today();
  late TimeOfDay _time = TimeOfDay.fromDateTime(
    _initial?.chargedAt ?? DateTime.now(),
  );
  late ChargingLocation? _location = _initial?.location;

  /// The edited record is a home charge whose amount the user entered.
  late final bool _homeAmountAtStart =
      _initial?.location == ChargingLocation.home &&
      _initial?.tariffPerKwh == null;

  /// The user enters the amount of a home charge instead of using a tariff.
  late bool _homeAmountEntered = _homeAmountAtStart;

  late final _energy = TextEditingController(
    text: _initial == null
        ? null
        : ChargingValidators.energyInputText(_initial.energyKwh),
  );
  late final _amount = TextEditingController(
    text: _initial == null || _initial.tariffPerKwh != null
        ? null
        : Money.toInputText(_initial.amountAgorot),
  );
  late final _odometer = TextEditingController(
    text: _initial?.odometerKm.toString(),
  );
  late final _before = TextEditingController(
    text: _initial?.batteryBefore.toString(),
  );
  late final _after = TextEditingController(
    text: _initial?.batteryAfter.toString(),
  );

  @override
  void dispose() {
    _controller.dispose();
    _deleting.dispose();
    for (final c in [_energy, _amount, _odometer, _before, _after]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _busy => _controller.isSaving || _deleting.isBusy;

  DateTime? get _chargedAt {
    final d = _date;
    return d == null
        ? null
        : DateTime(d.year, d.month, d.day, _time.hour, _time.minute);
  }

  /// The tariff this charge is priced with, or `null` when the amount is
  /// entered by the user.
  int? get _tariff => _location == ChargingLocation.home && !_homeAmountEntered
      ? _controller.tariff
      : null;

  Future<void> _save() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final details = ChargingValidators.buildDetails(
      chargedAt: _chargedAt!,
      energy: _energy.text,
      location: _location!,
      amount: _amount.text,
      tariff: _tariff,
      odometer: _odometer.text,
      batteryBefore: _before.text,
      batteryAfter: _after.text,
    );
    var outcome = await _controller.save(details);
    if (outcome is ChargingNeedsDecreaseConfirmation) {
      if (!mounted) return;
      final confirmed = await confirmOdometerDecrease(
        context,
        odometerKm: details.odometerKm,
        previous: outcome.previous,
        type: widget.vehicle.details.vehicleType,
        isCharge: true,
      );
      if (!confirmed || !mounted) return;
      outcome = await _controller.save(details, confirmDecrease: true);
    }
    if (outcome is ChargingSaved && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _setTariff() async {
    FocusScope.of(context).unfocus();
    final change = await showHomeTariffDialog(
      context,
      settings: widget.services.settings,
      ownerId: widget.ownerId,
      current: null,
    );
    if (change != null && mounted) _controller.tariffSaved(change.tariff);
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmDestructive(
      context,
      key: const Key('charging.deleteDialog'),
      title: l10n.chargingDeleteTitle,
      body: l10n.energyDeleteBody(
        'charge',
        energyEffect(widget.vehicle.details.vehicleType, isCharge: true),
      ),
      confirmLabel: l10n.recordDeleteConfirm,
    );
    if (!confirmed || !mounted) return;
    final deleted = await _deleting.run(
      () => widget.services.charging.deleteRecord(
        ownerId: widget.ownerId,
        vehicleId: widget.vehicle.id,
        recordId: widget.record!.id,
      ),
    );
    if (!deleted) return;
    showResultSnackBar(
      messenger,
      key: const Key('charging.deleted'),
      message: l10n.chargingDeleted,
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
                    ? l10n.chargingFormEditTitle
                    : l10n.chargingAdd,
              ),
            ),
          ),
          body: SafeArea(
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.page),
                child: ContentWidth(child: _fields(context, l10n)),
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
    String? error(ChargingFieldError? e) =>
        e == null ? null : l10n.chargingFieldErrorMessage(e);
    final failure = _controller.saveFailure;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.vehicle.displayName, style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(
          l10n.recordFormRequiredNote,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        RecordDateField(
          fieldKey: 'chargingForm.date',
          label: '${l10n.recordDateLabel} *',
          value: _date,
          enabled: !busy,
          lastDate: DateTime.now(),
          validator: (v) => error(ChargingValidators.date(v)),
          onChanged: (d) => setState(() => _date = d),
        ),
        RecordTimeField(
          fieldKey: 'chargingForm.time',
          label: '${l10n.chargingTimeLabel} *',
          value: _time,
          enabled: !busy,
          validator: (_) => error(ChargingValidators.time(_chargedAt)),
          onChanged: (t) => setState(() => _time = t),
        ),
        EnergyNumberField(
          fieldKey: const Key('chargingForm.energy'),
          controller: _energy,
          label: '${l10n.chargingEnergyLabel} *',
          decimal: true,
          enabled: !busy,
          validator: (v) => error(ChargingValidators.energy(v)),
          // The calculated home cost follows the energy.
          onChanged: (_) => setState(() {}),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          child: DropdownButtonFormField<ChargingLocation>(
            key: const Key('chargingForm.location'),
            initialValue: _location,
            isExpanded: true,
            autovalidateMode: AutovalidateMode.onUserInteractionIfError,
            validator: (v) => error(ChargingValidators.location(v)),
            decoration: InputDecoration(
              labelText: '${l10n.chargingLocationLabel} *',
            ),
            onChanged: busy
                ? null
                : (v) => setState(() {
                    _location = v;
                    _homeAmountEntered = _homeAmountAtStart;
                  }),
            items: [
              for (final place in ChargingLocation.values)
                DropdownMenuItem(
                  value: place,
                  child: Text(
                    l10n.chargingLocationName(place),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ),
        if (_location != null) _cost(l10n, theme, busy, error),
        EnergyNumberField(
          fieldKey: const Key('chargingForm.odometer'),
          controller: _odometer,
          label: '${l10n.chargingOdometerLabel} *',
          enabled: !busy,
          validator: (v) => error(ChargingValidators.odometer(v)),
        ),
        EnergyNumberField(
          fieldKey: const Key('chargingForm.batteryBefore'),
          controller: _before,
          label: '${l10n.chargingBatteryBeforeLabel} *',
          maxLength: 3,
          enabled: !busy,
          validator: (v) => error(ChargingValidators.batteryBefore(v)),
        ),
        EnergyNumberField(
          fieldKey: const Key('chargingForm.batteryAfter'),
          controller: _after,
          label: '${l10n.chargingBatteryAfterLabel} *',
          maxLength: 3,
          enabled: !busy,
          validator: (v) =>
              error(ChargingValidators.batteryAfter(v, before: _before.text)),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (failure != null) ...[
          MessageBanner.error(
            key: const Key('chargingForm.error'),
            message: l10n.recordSaveFailed(l10n.dataFailureMessage(failure)),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (_deleting.failure != null) ...[
          MessageBanner.error(
            key: const Key('chargingForm.deleteError'),
            message: l10n.recordDeleteFailed(
              l10n.dataFailureMessage(_deleting.failure!),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        AppPrimaryButton(
          key: const Key('chargingForm.save'),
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
                  key: const Key('chargingForm.delete'),
                  label: l10n.recordDelete,
                  icon: Icons.delete_outline,
                  onPressed: busy ? null : _delete,
                ),
          const SizedBox(height: AppSpacing.md),
        ],
        AppSecondaryButton(
          key: const Key('chargingForm.cancel'),
          label: l10n.commonCancel,
          onPressed: busy ? null : () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  /// The cost: calculated for a home charge with a tariff, otherwise
  /// entered (FUEL-FR-15/16).
  Widget _cost(
    AppLocalizations l10n,
    ThemeData theme,
    bool busy,
    String? Function(ChargingFieldError?) error,
  ) {
    if (_location != ChargingLocation.home || _homeAmountEntered) {
      return EnergyNumberField(
        fieldKey: const Key('chargingForm.amount'),
        controller: _amount,
        label: '${l10n.fuelAmountLabel} *',
        decimal: true,
        prefix: '\u20AA ',
        helper: l10n.chargingAmountHint,
        enabled: !busy,
        validator: (v) => error(ChargingValidators.amount(v)),
      );
    }
    final tariff = _controller.tariff;
    if (tariff != null) {
      final energy = ChargingValidators.parseEnergy(_energy.text).value;
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        child: SectionCard(
          key: const Key('chargingForm.homeCost'),
          title: l10n.chargingCostTitle,
          child: energy == null
              ? Text(l10n.chargingCostPending)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ltr(
                        l10n.formatMoney(
                          HomeTariff.costAgorot(
                            energyHundredths: energy,
                            tariff: tariff,
                          ),
                        ),
                      ),
                      key: const Key('chargingForm.homeCostValue'),
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    Text(
                      l10n.chargingCostFormula(
                        isolated(l10n.formatKwh(energy / 100)),
                        l10n.formatTariff(tariff),
                      ),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (_initial?.tariffPerKwh != null)
                      Text(
                        l10n.chargingRecordTariffNote,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
        ),
      );
    }
    final status = _controller.tariffStatus;
    if (status == HomeTariffStatus.loading) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        child: Center(
          child: CircularProgressIndicator(
            key: const Key('chargingForm.tariffLoading'),
            semanticsLabel: l10n.chargingTariffLoading,
          ),
        ),
      );
    }
    final failed = status == HomeTariffStatus.failed;
    // No tariff: saving is not possible until one is set or the amount is
    // entered.
    return FormField<void>(
      validator: (_) => l10n.chargingTariffNeeded,
      builder: (state) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        child: Column(
          key: const Key('chargingForm.noTariff'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (failed)
              MessageBanner.error(
                key: const Key('chargingForm.tariffFailed'),
                message: l10n.chargingTariffLoadFailed,
              )
            else
              MessageBanner.info(
                message: l10n.chargingNoTariff,
                icon: Icons.bolt_outlined,
              ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                if (failed)
                  FilledButton.tonal(
                    key: const Key('chargingForm.retryTariff'),
                    onPressed: busy ? null : _controller.loadTariff,
                    child: Text(l10n.commonRetry),
                  )
                else
                  FilledButton.tonal(
                    key: const Key('chargingForm.setTariff'),
                    onPressed: busy ? null : _setTariff,
                    child: Text(l10n.chargingSetTariff),
                  ),
                OutlinedButton(
                  key: const Key('chargingForm.enterAmount'),
                  onPressed: busy
                      ? null
                      : () => setState(() => _homeAmountEntered = true),
                  child: Text(l10n.chargingEnterAmount),
                ),
              ],
            ),
            if (state.errorText != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  state.errorText!,
                  key: const Key('chargingForm.tariffError'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
