import 'package:flutter/widgets.dart';

/// The direction of user-written [text], decided by its first strong
/// character as in HTML's `dir="auto"` (Unicode bidi rules P2–P3): a Hebrew
/// or Arabic letter makes it right-to-left, any other letter left-to-right.
/// Text without letters (digits, punctuation, emoji) takes [fallback], the
/// direction of the surrounding UI.
TextDirection textDirectionOf(String text, {required TextDirection fallback}) {
  for (final rune in text.runes) {
    if (_isRtlLetter(rune)) return TextDirection.rtl;
    if (_isLtrLetter(rune)) return TextDirection.ltr;
  }
  return fallback;
}

bool _isRtlLetter(int c) =>
    (c >= 0x0590 && c <= 0x08FF) || // Hebrew, Arabic, Syriac, Thaana…
    (c >= 0xFB1D && c <= 0xFDFF) || // Hebrew and Arabic presentation forms
    (c >= 0xFE70 && c <= 0xFEFF);

bool _isLtrLetter(int c) =>
    (c >= 0x41 && c <= 0x5A) ||
    (c >= 0x61 && c <= 0x7A) ||
    // Accented Latin letters (without the ×/÷ signs), then Greek,
    // Cyrillic and Armenian; combining marks and modifiers stay neutral.
    (c >= 0xC0 && c <= 0x024F && c != 0xD7 && c != 0xF7) ||
    (c >= 0x0370 && c <= 0x058F);
