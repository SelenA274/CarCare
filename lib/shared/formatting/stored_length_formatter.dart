import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

import 'text_limit.dart';

/// Keeps a text field within [maxLength] as `firestore.rules` counts it
/// ([TextLimit.storedLength], UTF-16 code units of the trimmed text): a
/// letter in Hebrew or English counts 1, most emoji 2 or more.
///
/// Typing past the limit is not accepted. Pasted text is kept up to the
/// limit and cut only between characters as the user sees them (grapheme
/// clusters), so an emoji, a flag or a letter with its marks is never split.
class StoredLengthLimitFormatter extends TextInputFormatter {
  const StoredLengthLimitFormatter(this.maxLength);

  final int maxLength;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final next = newValue.text;
    if (TextLimit.fits(next, maxLength) ||
        TextLimit.storedLength(next) <= TextLimit.storedLength(oldValue.text)) {
      // Within the limit, or shorter than before (deleting is always fine).
      return newValue;
    }
    final old = oldValue.text;
    // The part that changed: same text before [start] and after [end].
    var start = 0;
    final common = min(old.length, next.length);
    while (start < common && old.codeUnitAt(start) == next.codeUnitAt(start)) {
      start++;
    }
    var end = 0;
    while (end < common - start &&
        old.codeUnitAt(old.length - 1 - end) ==
            next.codeUnitAt(next.length - 1 - end)) {
      end++;
    }
    // Never inside a surrogate pair.
    if (start > 0 && _isHighSurrogate(next.codeUnitAt(start - 1))) start--;
    if (end > 0 && _isLowSurrogate(next.codeUnitAt(next.length - end))) end--;
    final before = next.substring(0, start);
    final after = next.substring(next.length - end);
    final kept = StringBuffer();
    for (final character
        in next.substring(start, next.length - end).characters) {
      if (!TextLimit.fits('$before$kept$character$after', maxLength)) break;
      kept.write(character);
    }
    final text = '$before$kept$after';
    if (!TextLimit.fits(text, maxLength)) return oldValue;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: before.length + kept.length),
    );
  }

  static bool _isHighSurrogate(int unit) => unit >= 0xD800 && unit <= 0xDBFF;
  static bool _isLowSurrogate(int unit) => unit >= 0xDC00 && unit <= 0xDFFF;
}
