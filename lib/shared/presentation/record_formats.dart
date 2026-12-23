import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';

/// Locale-aware formatting for records: dates, ₪ amounts, litres and
/// consumption (NFR-17). Numbers are wrapped as left-to-right isolates by
/// the widgets that place them inside Hebrew text.
extension RecordFormats on AppLocalizations {
  /// "14 Dec 2026" / "14 בדצמ׳ 2026".
  String formatDate(DateTime date) => DateFormat.yMMMd(localeName).format(date);

  /// "December 2026" / "דצמבר 2026".
  String formatMonth(int year, int month) =>
      DateFormat.yMMMM(localeName).format(DateTime(year, month));

  /// ₪ in the interface language's format, always with agorot:
  /// "₪1,234.50" (EN), "\u200F1,234.50 \u200F₪" (HE).
  String formatMoney(int agorot) => NumberFormat.currency(
    locale: localeName,
    symbol: '\u20AA',
    decimalDigits: 2,
  ).format(agorot / 100);

  /// "14:30"; the 24-hour clock in both languages.
  String formatTime(int hour, int minute) =>
      DateFormat.Hm(localeName).format(DateTime(2000, 1, 1, hour, minute));

  /// "40.5 L".
  String formatLiters(double liters) => litersValue(
    NumberFormat.decimalPatternDigits(
      locale: localeName,
      decimalDigits: 2,
    ).format(liters).replaceFirst(RegExp(r'[.,]00$'), ''),
  );

  /// "14.2 km/L".
  String formatKmPerLiter(double value) => kmPerLiterValue(
    NumberFormat.decimalPatternDigits(
      locale: localeName,
      decimalDigits: 1,
    ).format(value),
  );

  /// "40.5 kWh".
  String formatKwh(double kwh) => vehicleBatteryValue(
    NumberFormat.decimalPatternDigits(
      locale: localeName,
      decimalDigits: 2,
    ).format(kwh).replaceFirst(RegExp(r'[.,]00$'), ''),
  );

  /// "15.0 kWh/100 km".
  String formatKwhPer100Km(double value) => kwhPer100KmValue(
    NumberFormat.decimalPatternDigits(
      locale: localeName,
      decimalDigits: 1,
    ).format(value),
  );

  /// "₪40.00 per 100 km". The amount is isolated, so the sentence reads
  /// correctly in Hebrew too.
  String formatCostPer100Km(int agorot) =>
      costPer100KmValue(_inSentence(formatMoney(agorot)));

  /// "₪0.6402 per kWh", from 1/10,000 ₪, with two to four decimals.
  String formatTariff(int tariff) {
    final price = NumberFormat.currency(locale: localeName, symbol: '\u20AA')
      ..minimumFractionDigits = 2
      ..maximumFractionDigits = 4;
    return tariffValue(_inSentence(price.format(tariff / 10000)));
  }

  /// "1,234 km".
  String formatKm(int km) =>
      vehicleOdometerValue(NumberFormat.decimalPattern(localeName).format(km));

  /// "+4.2%" / "−3.1%".
  String formatPercentChange(double percent) {
    final text = NumberFormat.decimalPatternDigits(
      locale: localeName,
      decimalDigits: 1,
    ).format(percent.abs());
    return percent >= 0 ? '+$text%' : '\u2212$text%';
  }

  /// Isolates an [amount] inside a sentence. The Hebrew format's no-break
  /// space would end up next to the sentence's own space.
  String _inSentence(String amount) =>
      '\u2066${amount.replaceAll('\u00A0', '')}\u2069';
}
