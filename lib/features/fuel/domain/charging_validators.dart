import '../../../shared/formatting/calendar_date.dart';
import '../../../shared/formatting/decimal_input.dart';
import 'charging_record.dart';
import 'fuel_validators.dart';
import 'home_tariff.dart';

/// Field errors of the charging form (FUEL-FR-12, 13, 16).
enum ChargingFieldError {
  dateRequired,
  dateInvalid,
  dateInFuture,

  /// Today, but later than now.
  timeInFuture,
  energyRequired,
  energyInvalid,
  energyTooManyDecimals,

  /// Zero or negative (FUEL-FR-13).
  energyNotPositive,
  energyTooLarge,
  locationRequired,
  amountRequired,
  amountInvalid,
  amountTooManyDecimals,

  /// ₪0 is allowed (free charging), a negative amount is not (FUEL-FR-16).
  amountNegative,
  amountTooLarge,
  odometerRequired,
  odometerInvalid,
  odometerTooLarge,
  batteryRequired,

  /// Not a whole number from 0 to 100 (FUEL-FR-13).
  batteryInvalid,

  /// "After" is not higher than "before" (FUEL-FR-13).
  batteryNotHigher,
}

/// Field errors of the home tariff (FUEL-FR-15).
enum TariffFieldError {
  required,
  invalid,
  tooManyDecimals,
  notPositive,
  tooLarge,
}

/// Pure validation and parsing for the charging form and the home tariff.
/// The same limits are enforced by `firestore.rules`.
abstract final class ChargingValidators {
  /// 1,000 kWh: a technical bound for one charge.
  static const int maxEnergyHundredths = 100000;

  static final RegExp _digits = RegExp(r'^[0-9]+$');

  static ChargingFieldError? date(DateTime? value, {DateTime? now}) {
    if (value == null) return ChargingFieldError.dateRequired;
    if (!CalendarDate.isSupported(value)) return ChargingFieldError.dateInvalid;
    if (CalendarDate.dateOnly(value).isAfter(CalendarDate.today(now))) {
      return ChargingFieldError.dateInFuture;
    }
    return null;
  }

  /// The time of day of [value]; a later day is reported by [date].
  static ChargingFieldError? time(DateTime? value, {DateTime? now}) {
    if (value == null || date(value, now: now) != null) return null;
    return value.isAfter(now ?? DateTime.now())
        ? ChargingFieldError.timeInFuture
        : null;
  }

  static ChargingFieldError? energy(String? value) =>
      switch (parseEnergy(value ?? '').error) {
        null => null,
        DecimalInputError.required => ChargingFieldError.energyRequired,
        DecimalInputError.invalid => ChargingFieldError.energyInvalid,
        DecimalInputError.tooManyDecimals =>
          ChargingFieldError.energyTooManyDecimals,
        DecimalInputError.notPositive ||
        DecimalInputError.negative => ChargingFieldError.energyNotPositive,
        DecimalInputError.tooLarge => ChargingFieldError.energyTooLarge,
      };

  static ChargingFieldError? location(ChargingLocation? value) =>
      value == null ? ChargingFieldError.locationRequired : null;

  static ChargingFieldError? amount(String? value) =>
      switch (Money.parse(value ?? '', allowZero: true).error) {
        null => null,
        DecimalInputError.required => ChargingFieldError.amountRequired,
        DecimalInputError.invalid => ChargingFieldError.amountInvalid,
        DecimalInputError.tooManyDecimals =>
          ChargingFieldError.amountTooManyDecimals,
        DecimalInputError.notPositive ||
        DecimalInputError.negative => ChargingFieldError.amountNegative,
        DecimalInputError.tooLarge => ChargingFieldError.amountTooLarge,
      };

  static ChargingFieldError? odometer(String? value) =>
      switch (FuelValidators.odometer(value)) {
        null => null,
        FuelFieldError.odometerRequired => ChargingFieldError.odometerRequired,
        FuelFieldError.odometerTooLarge => ChargingFieldError.odometerTooLarge,
        _ => ChargingFieldError.odometerInvalid,
      };

  static ChargingFieldError? batteryBefore(String? value) =>
      _percent(value).error;

  /// [before] is the text of the "before" field; its own errors are
  /// reported there.
  static ChargingFieldError? batteryAfter(String? value, {String? before}) {
    final (value: after, :error) = _percent(value);
    if (error != null) return error;
    final start = _percent(before).value;
    if (start != null && after! <= start) {
      return ChargingFieldError.batteryNotHigher;
    }
    return null;
  }

  static ({int? value, ChargingFieldError? error}) _percent(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) {
      return (value: null, error: ChargingFieldError.batteryRequired);
    }
    final number = _digits.hasMatch(text) ? int.tryParse(text) : null;
    if (number == null || number > 100) {
      return (value: null, error: ChargingFieldError.batteryInvalid);
    }
    return (value: number, error: null);
  }

  /// kWh × 100.
  static ({int? value, DecimalInputError? error}) parseEnergy(String text) =>
      DecimalInput.parseScaled(
        text,
        decimals: 2,
        maxScaled: maxEnergyHundredths,
      );

  static String energyInputText(double kwh) =>
      DecimalInput.toInputText((kwh * 100).round(), decimals: 2);

  static TariffFieldError? tariff(String? value) =>
      switch (HomeTariff.parse(value ?? '').error) {
        null => null,
        DecimalInputError.required => TariffFieldError.required,
        DecimalInputError.invalid => TariffFieldError.invalid,
        DecimalInputError.tooManyDecimals => TariffFieldError.tooManyDecimals,
        DecimalInputError.notPositive ||
        DecimalInputError.negative => TariffFieldError.notPositive,
        DecimalInputError.tooLarge => TariffFieldError.tooLarge,
      };

  /// Builds the details from validated form values. With [tariff] (home
  /// charging) the cost is calculated and [amount] is ignored.
  static ChargingDetails buildDetails({
    required DateTime chargedAt,
    required String energy,
    required ChargingLocation location,
    required String amount,
    required int? tariff,
    required String odometer,
    required String batteryBefore,
    required String batteryAfter,
  }) {
    final hundredths = parseEnergy(energy).value!;
    return ChargingDetails(
      chargedAt: DateTime(
        chargedAt.year,
        chargedAt.month,
        chargedAt.day,
        chargedAt.hour,
        chargedAt.minute,
      ),
      energyKwh: hundredths / 100,
      location: location,
      amountAgorot: tariff == null
          ? Money.parse(amount, allowZero: true).value!
          : HomeTariff.costAgorot(energyHundredths: hundredths, tariff: tariff),
      tariffPerKwh: tariff,
      odometerKm: int.parse(odometer.trim()),
      batteryBefore: int.parse(batteryBefore.trim()),
      batteryAfter: int.parse(batteryAfter.trim()),
    );
  }
}
