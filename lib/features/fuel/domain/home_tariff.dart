import '../../../shared/formatting/decimal_input.dart';

/// The user's home electricity price per kWh, set in the account settings
/// (FUEL-FR-15, FR-039).
///
/// Stored as a whole number of 1/10,000 ₪, because electricity prices have
/// more than two decimals (₪0.6402 → 6402).
abstract final class HomeTariff {
  static const int decimals = 4;

  /// ₪10 per kWh: a technical upper bound, also in `firestore.rules`.
  static const int maxScaled = 100000;

  static ({int? value, DecimalInputError? error}) parse(String text) =>
      DecimalInput.parseScaled(text, decimals: decimals, maxScaled: maxScaled);

  static String toInputText(int tariff) =>
      DecimalInput.toInputText(tariff, decimals: decimals);

  /// Cost in agorot of [energyHundredths] (kWh × 100) at [tariff], rounded
  /// half up. Whole-number arithmetic, so no floating-point error.
  static int costAgorot({required int energyHundredths, required int tariff}) =>
      (energyHundredths * tariff + 5000) ~/ 10000;
}
