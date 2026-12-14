import '../../../shared/formatting/calendar_date.dart';
import '../../../shared/formatting/decimal_input.dart';
import 'fuel_record.dart';

/// Field errors of the refuelling form (FUEL-FR-01/02).
enum FuelFieldError {
  dateRequired,
  dateInFuture,

  /// Outside the supported calendar range (CalendarDate.minYear …).
  dateInvalid,
  litersRequired,
  litersInvalid,
  litersTooManyDecimals,

  /// Zero or negative (FUEL-FR-02).
  litersNotPositive,
  litersTooLarge,
  amountRequired,
  amountInvalid,
  amountTooManyDecimals,

  /// Zero or negative (FUEL-FR-02).
  amountNotPositive,
  amountTooLarge,
  odometerRequired,
  odometerInvalid,
  odometerTooLarge,
}

/// Pure validation and parsing for the refuelling form. The same limits
/// are enforced by `firestore.rules`.
abstract final class FuelValidators {
  /// A technical bound for one refuelling (trucks, jerrycans included).
  static const int maxLitersHundredths = 100000; // 1,000 L
  static const int odometerMaxKm = 2000000;
  static const int odometerMaxLength = 7;

  static final RegExp _digits = RegExp(r'^[0-9]+$');

  static FuelFieldError? date(DateTime? value, {DateTime? now}) {
    if (value == null) return FuelFieldError.dateRequired;
    if (!CalendarDate.isSupported(value)) return FuelFieldError.dateInvalid;
    if (CalendarDate.dateOnly(value).isAfter(CalendarDate.today(now))) {
      return FuelFieldError.dateInFuture;
    }
    return null;
  }

  static FuelFieldError? liters(String? value) => switch (_parseLiters(
    value ?? '',
  ).error) {
    null => null,
    DecimalInputError.required => FuelFieldError.litersRequired,
    DecimalInputError.invalid => FuelFieldError.litersInvalid,
    DecimalInputError.tooManyDecimals => FuelFieldError.litersTooManyDecimals,
    DecimalInputError.notPositive ||
    DecimalInputError.negative => FuelFieldError.litersNotPositive,
    DecimalInputError.tooLarge => FuelFieldError.litersTooLarge,
  };

  static FuelFieldError? amount(String? value) => switch (Money.parse(
    value ?? '',
  ).error) {
    null => null,
    DecimalInputError.required => FuelFieldError.amountRequired,
    DecimalInputError.invalid => FuelFieldError.amountInvalid,
    DecimalInputError.tooManyDecimals => FuelFieldError.amountTooManyDecimals,
    DecimalInputError.notPositive ||
    DecimalInputError.negative => FuelFieldError.amountNotPositive,
    DecimalInputError.tooLarge => FuelFieldError.amountTooLarge,
  };

  static FuelFieldError? odometer(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return FuelFieldError.odometerRequired;
    if (!_digits.hasMatch(text)) return FuelFieldError.odometerInvalid;
    if (int.parse(text) > odometerMaxKm) return FuelFieldError.odometerTooLarge;
    return null;
  }

  static ({int? value, DecimalInputError? error}) _parseLiters(String text) =>
      DecimalInput.parseScaled(
        text,
        decimals: 2,
        maxScaled: maxLitersHundredths,
      );

  static String litersInputText(double liters) =>
      DecimalInput.toInputText((liters * 100).round(), decimals: 2);

  /// Builds the details from validated form values.
  static FuelDetails buildDetails({
    required DateTime date,
    required String liters,
    required String amount,
    required String odometer,
    required bool fullTank,
  }) => FuelDetails(
    date: CalendarDate.dateOnly(date),
    liters: _parseLiters(liters).value! / 100,
    amountAgorot: Money.parse(amount).value!,
    odometerKm: int.parse(odometer.trim()),
    fullTank: fullTank,
  );

  /// The latest refuel on an earlier date when [odometerKm] is lower than
  /// its odometer, otherwise `null`. A lower reading requires a correction
  /// or an explicit confirmation (FUEL-FR-03). [others] are the vehicle's
  /// other refuels (without the one being edited).
  static FuelRecord? decreaseAgainst(
    Iterable<FuelRecord> others, {
    required DateTime date,
    required int odometerKm,
  }) {
    // Same-day refuels with a higher odometer are "later" by the
    // chronological order, so compare with every refuel on an earlier
    // date, and take the latest of them.
    FuelRecord? latestEarlier;
    for (final r in others) {
      if (!r.date.isBefore(date)) continue;
      if (latestEarlier == null ||
          FuelRecord.chronological(latestEarlier, r) < 0) {
        latestEarlier = r;
      }
    }
    if (latestEarlier != null && odometerKm < latestEarlier.odometerKm) {
      return latestEarlier;
    }
    return null;
  }
}
