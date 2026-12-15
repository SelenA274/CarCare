// Direction of user-written text (dir="auto": the first strong character).
import 'package:car_care/shared/formatting/text_direction.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TextDirection of(String text, [TextDirection f = TextDirection.rtl]) =>
      textDirectionOf(text, fallback: f);

  test('the first letter decides', () {
    expect(of('How often should I change the oil?'), TextDirection.ltr);
    expect(of('כל כמה זמן להחליף שמן?'), TextDirection.rtl);
    expect(of('Kia Niro – מתי הטיפול?'), TextDirection.ltr);
    expect(of('מה עם ה-Kia Niro?'), TextDirection.rtl);
    expect(of('ما هو؟', TextDirection.ltr), TextDirection.rtl);
    expect(of('Ölwechsel?'), TextDirection.ltr);
    expect(of('Масло?'), TextDirection.ltr);
  });

  test(
    'digits, punctuation and symbols before the first letter are skipped',
    () {
      expect(of('2026 – how much did I spend?'), TextDirection.ltr);
      expect(of('"10,000" ק"מ?', TextDirection.ltr), TextDirection.rtl);
      expect(of('× 2 oil?'), TextDirection.ltr);
    },
  );

  test('without letters the fallback is used', () {
    expect(of('2026?'), TextDirection.rtl);
    expect(of('2026?', TextDirection.ltr), TextDirection.ltr);
    expect(of(''), TextDirection.rtl);
    expect(of('🚗 ?!', TextDirection.ltr), TextDirection.ltr);
  });
}
