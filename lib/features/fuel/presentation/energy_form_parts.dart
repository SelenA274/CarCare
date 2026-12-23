import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/presentation/record_formats.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../vehicles/domain/vehicle.dart';
import '../domain/charging_record.dart';
import '../domain/charging_validators.dart';
import '../domain/fuel_validators.dart';
import '../domain/odometer_history.dart';

/// A number field of the refuelling and charging forms, with its error
/// under it.
class EnergyNumberField extends StatelessWidget {
  const EnergyNumberField({
    super.key,
    required this.fieldKey,
    required this.controller,
    required this.label,
    required this.enabled,
    required this.validator,
    this.decimal = false,
    this.maxLength = FuelValidators.odometerMaxLength,
    this.prefix,
    this.helper,
    this.onChanged,
  });

  final Key fieldKey;
  final TextEditingController controller;
  final String label;
  final bool enabled;
  final FormFieldValidator<String> validator;
  final bool decimal;

  /// Digits allowed in a whole-number field.
  final int maxLength;
  final String? prefix;
  final String? helper;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.lg),
    child: TextFormField(
      key: fieldKey,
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
        LengthLimitingTextInputFormatter(decimal ? 12 : maxLength),
      ],
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      validator: validator,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        prefixText: prefix,
        helperText: helper,
        helperMaxLines: 4,
        errorMaxLines: 4,
      ),
    ),
  );
}

/// What a refuel or charge of a vehicle of [type] is used to calculate:
/// the wording of the delete and lower-odometer dialogs follows it.
String energyEffect(VehicleType type, {required bool isCharge}) {
  if (type.showsEnergyCost) return 'cost';
  final counts = isCharge
      ? type.showsElectricConsumption
      : type.showsFuelConsumption;
  return counts ? 'consumption' : 'other';
}

/// Asks to correct or confirm an odometer lower than at [previous]
/// (FUEL-FR-03/14). Returns `true` only when confirmed.
Future<bool> confirmOdometerDecrease(
  BuildContext context, {
  required int odometerKm,
  required OdometerEntry previous,
  required VehicleType type,
  required bool isCharge,
}) async {
  final l10n = AppLocalizations.of(context);
  final odometer = isolated(l10n.formatKm(odometerKm));
  final previousKm = isolated(l10n.formatKm(previous.odometerKm));
  // With the time: the previous record can be on the same day.
  final date =
      '${l10n.formatDate(previous.at)} '
      '${ltr(l10n.formatTime(previous.at.hour, previous.at.minute))}';
  // Vehicles that are only refuelled keep the plain refuel wording.
  final refuelsOnly =
      !isCharge && !previous.isCharge && type.showsFuelConsumption;
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      key: const Key('fuel.decreaseDialog'),
      icon: const Icon(Icons.warning_amber_rounded),
      title: Text(
        refuelsOnly ? l10n.fuelDecreaseTitle : l10n.energyDecreaseTitle,
      ),
      content: SingleChildScrollView(
        child: Text(
          refuelsOnly
              ? l10n.fuelDecreaseBody(odometer, previousKm, date)
              : l10n
                    .energyDecreaseBody(
                      odometer,
                      previous.isCharge ? 'charge' : 'refuel',
                      previousKm,
                      date,
                      energyEffect(type, isCharge: isCharge),
                    )
                    .trim(),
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

/// Localized texts of the charging form and list (NFR-17).
extension ChargingMessages on AppLocalizations {
  String chargingLocationName(ChargingLocation location) => switch (location) {
    ChargingLocation.home => chargingLocationHome,
    ChargingLocation.publicStation => chargingLocationPublic,
    ChargingLocation.other => chargingLocationOther,
  };

  String chargingFieldErrorMessage(ChargingFieldError error) => switch (error) {
    ChargingFieldError.dateRequired => recordDateRequired,
    ChargingFieldError.dateInvalid => recordDateInvalid,
    ChargingFieldError.dateInFuture => recordDateInFuture,
    ChargingFieldError.timeInFuture => recordTimeInFuture,
    ChargingFieldError.energyRequired => chargingEnergyRequired,
    ChargingFieldError.energyInvalid => chargingEnergyInvalid,
    ChargingFieldError.energyTooManyDecimals => recordAmountTooManyDecimals,
    ChargingFieldError.energyNotPositive => chargingEnergyNotPositive,
    ChargingFieldError.energyTooLarge => chargingEnergyTooLarge,
    ChargingFieldError.locationRequired => chargingLocationRequired,
    ChargingFieldError.amountRequired => chargingAmountRequired,
    ChargingFieldError.amountInvalid => recordAmountInvalid,
    ChargingFieldError.amountTooManyDecimals => recordAmountTooManyDecimals,
    ChargingFieldError.amountNegative => chargingAmountNegative,
    ChargingFieldError.amountTooLarge => recordAmountTooLarge,
    ChargingFieldError.odometerRequired => fuelOdometerRequired,
    ChargingFieldError.odometerInvalid => recordOdometerInvalid,
    ChargingFieldError.odometerTooLarge => recordOdometerTooLarge,
    ChargingFieldError.batteryRequired => chargingBatteryRequired,
    ChargingFieldError.batteryInvalid => chargingBatteryInvalid,
    ChargingFieldError.batteryNotHigher => chargingBatteryNotHigher,
  };
}

/// The title of SCR-08 for a vehicle of [type].
String energyLogTitle(AppLocalizations l10n, VehicleType type) =>
    type.canRefuel && type.canCharge
    ? l10n.fuelAndChargingLogTitle
    : type.canCharge
    ? l10n.chargingLogTitle
    : l10n.fuelLogTitle;

IconData energyLogIcon(VehicleType type) => type.canRefuel
    ? Icons.local_gas_station_outlined
    : Icons.ev_station_outlined;
