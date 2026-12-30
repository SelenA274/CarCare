// StoredLengthLimitFormatter: the note limit (FMC-AC-08) counted as the
// rules count it (UTF-16 code units), never splitting a character.
import 'package:car_care/shared/formatting/stored_length_formatter.dart';
import 'package:car_care/shared/formatting/text_limit.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const formatter = StoredLengthLimitFormatter(10);

TextEditingValue value(String text, [int? cursor]) => TextEditingValue(
  text: text,
  selection: TextSelection.collapsed(offset: cursor ?? text.length),
);

/// Types or pastes [inserted] at [cursor] in [old].
TextEditingValue insert(String old, String inserted, {int? cursor}) {
  final at = cursor ?? old.length;
  final next = old.substring(0, at) + inserted + old.substring(at);
  return formatter.formatEditUpdate(
    value(old, at),
    value(next, at + inserted.length),
  );
}

void main() {
  test('within the limit: unchanged', () {
    final result = insert('abc', 'def');
    expect(result.text, 'abcdef');
    expect(result.selection.baseOffset, 6);
  });

  test('typing at the limit is not accepted (Hebrew counts 1)', () {
    expect(insert('א' * 10, 'ב').text, 'א' * 10);
    expect(insert('א' * 9, 'ב').text, '${'א' * 9}ב');
  });

  test('pasting is cut at the limit, the cursor after the kept part', () {
    final result = insert('abc', 'defghijklmnop');
    expect(result.text, 'abcdefghij');
    expect(result.selection.baseOffset, 10);
  });

  test('pasting in the middle keeps the text after the cursor', () {
    final result = insert('abcdef', 'XYZW12', cursor: 3);
    expect(result.text, 'abcXYZWdef');
    expect(TextLimit.storedLength(result.text), 10);
    expect(result.selection.baseOffset, 7);
  });

  test('an emoji counts 2 and is never split', () {
    // 9 units + an emoji (2) would be 11: the emoji is not accepted.
    expect(insert('a' * 9, '😀').text, 'a' * 9);
    expect(insert('a' * 8, '😀').text, '${'a' * 8}😀');
    expect(insert('a' * 7, '😀😀').text, '${'a' * 7}😀');
  });

  test('a skin tone, a family (ZWJ) and a flag stay whole', () {
    const thumbs = '👍🏽'; // 4 units
    const family = '👨‍👩‍👧'; // 8 units
    const flag = '🇮🇱'; // 4 units
    expect(insert('a' * 7, thumbs).text, 'a' * 7);
    expect(insert('a' * 6, thumbs).text, '${'a' * 6}$thumbs');
    expect(insert('a' * 3, family).text, 'a' * 3);
    expect(insert('a' * 2, family).text, '${'a' * 2}$family');
    expect(insert('a' * 7, flag).text, 'a' * 7);
    expect(insert('', '$flag$flag$flag').text, '$flag$flag');
  });

  test('a skin tone added to an emoji at the limit is not accepted', () {
    final old = '${'a' * 8}👍';
    expect(insert(old, '🏽').text, old);
  });

  test('deleting is always accepted, even over the limit', () {
    final over = 'a' * 12;
    final result = formatter.formatEditUpdate(value(over), value('a' * 11));
    expect(result.text, 'a' * 11);
  });

  test('replacing a selection with shorter text is accepted', () {
    final result = formatter.formatEditUpdate(
      const TextEditingValue(
        text: 'abcdefghij',
        selection: TextSelection(baseOffset: 0, extentOffset: 5),
      ),
      value('Xfghij', 1),
    );
    expect(result.text, 'Xfghij');
  });

  test('spaces around the note are not counted (stored trimmed)', () {
    expect(insert('  ${'a' * 9}', 'b').text, '  ${'a' * 9}b');
  });
}
