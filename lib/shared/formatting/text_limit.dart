/// Text length as `firestore.rules` measures it.
///
/// The rules' `string.size()` counts UTF-16 code units (verified against
/// the Firestore Emulator): a letter in English, Hebrew or Arabic counts 1,
/// most emoji count 2, and an emoji with a skin tone or a family emoji
/// counts 4 or more. Flutter's `maxLength` counts characters as the user
/// sees them (grapheme clusters), so it would accept text that the server
/// rejects. Forms validate with [storedLength] instead.
///
/// Code units are never fewer than Unicode code points, so text within the
/// limit here is also within it if the server counted code points.
abstract final class TextLimit {
  /// The length of [text] as stored (trimmed), in UTF-16 code units.
  static int storedLength(String? text) => (text ?? '').trim().length;

  /// Whether [text] fits in [maxLength] once stored.
  static bool fits(String? text, int maxLength) =>
      storedLength(text) <= maxLength;
}
