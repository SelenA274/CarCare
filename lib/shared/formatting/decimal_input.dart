/// Why a typed decimal number was rejected.
enum DecimalInputError {
  /// Empty while a value is required.
  required,

  /// Not a number (letters, several separators, thousands separators).
  invalid,

  /// More decimal places than allowed (e.g. "12.345" for money).
  tooManyDecimals,

  /// Zero or negative where a positive value is required.
  notPositive,

  /// Negative where zero is allowed.
  negative,

  /// Above the allowed maximum.
  tooLarge,
}

/// Parses numbers typed by the user into exact integers, so money is never
/// stored as a floating-point value (₪450.50 → 45050 agorot).
///
/// Accepts "450", "450.5", "450,50" (comma as the decimal separator, common
/// on Hebrew keyboards), with surrounding spaces and an optional leading
/// "₪". Rejects thousands separators, signs other than a leading minus, and
/// more than [decimals] decimal places.
abstract final class DecimalInput {
  static final RegExp _number = RegExp(r'^(-?)(\d+)(?:[.,](\d*))?$');

  /// The value of [text] times 10^[decimals], or the reason it is invalid.
  ///
  /// [allowZero] accepts 0 (e.g. a free service) but still rejects
  /// negative values. [maxScaled] is the largest allowed scaled value.
  static ({int? value, DecimalInputError? error}) parseScaled(
    String text, {
    required int decimals,
    required int maxScaled,
    bool allowZero = false,
  }) {
    final t = text.trim().replaceAll('\u20AA', '').replaceAll(' ', '');
    if (t.isEmpty) return (value: null, error: DecimalInputError.required);
    final match = _number.firstMatch(t);
    if (match == null) return (value: null, error: DecimalInputError.invalid);
    final negative = match.group(1)!.isNotEmpty;
    final whole = match.group(2)!;
    final fraction = match.group(3) ?? '';
    if (fraction.length > decimals) {
      return (value: null, error: DecimalInputError.tooManyDecimals);
    }
    // Guards int parsing; any longer value is far above every maximum.
    if (whole.length > 12) {
      return (value: null, error: DecimalInputError.tooLarge);
    }
    final scale = _pow10(decimals);
    final scaled =
        int.parse(whole) * scale +
        (fraction.isEmpty ? 0 : int.parse(fraction.padRight(decimals, '0')));
    if (negative && scaled != 0) {
      return (
        value: null,
        error: allowZero
            ? DecimalInputError.negative
            : DecimalInputError.notPositive,
      );
    }
    if (scaled == 0 && !allowZero) {
      return (value: null, error: DecimalInputError.notPositive);
    }
    if (scaled > maxScaled) {
      return (value: null, error: DecimalInputError.tooLarge);
    }
    return (value: scaled, error: null);
  }

  /// Text for an input field showing [scaled] / 10^[decimals], without
  /// trailing zeros ("450.5", "450").
  static String toInputText(int scaled, {required int decimals}) {
    final scale = _pow10(decimals);
    final whole = scaled ~/ scale;
    final fraction = (scaled % scale)
        .toString()
        .padLeft(decimals, '0')
        .replaceFirst(RegExp(r'0+$'), '');
    return fraction.isEmpty ? '$whole' : '$whole.$fraction';
  }

  static int _pow10(int n) {
    var result = 1;
    for (var i = 0; i < n; i++) {
      result *= 10;
    }
    return result;
  }
}

/// Money in agorot (1 ₪ = 100 agorot). The only currency is ₪ (PRD §14).
abstract final class Money {
  /// ₪1,000,000: a technical upper bound for one amount.
  static const int maxAgorot = 100000000;

  static ({int? value, DecimalInputError? error}) parse(
    String text, {
    bool allowZero = false,
  }) => DecimalInput.parseScaled(
    text,
    decimals: 2,
    maxScaled: maxAgorot,
    allowZero: allowZero,
  );

  static String toInputText(int agorot) =>
      DecimalInput.toInputText(agorot, decimals: 2);
}
