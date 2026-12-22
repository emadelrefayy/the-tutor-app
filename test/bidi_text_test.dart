// المعادلات جوه النص العربي: الرقمين ما يتبدلوش مكانهم.
import 'package:exam_night/core/l10n/bidi_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('الطرح والقسمة بيتعزلوا كوحدة واحدة', () {
    expect(isolateMath('ما ناتج ١٢ − ٥ ؟'), 'ما ناتج \u2066١٢ − ٥\u2069 ؟');
    expect(isolateMath('اقسم ٢٠ ÷ ٤'), 'اقسم \u2066٢٠ ÷ ٤\u2069');
    expect(isolateMath('٧ × ٨'), '\u2066٧ × ٨\u2069');
  });

  test('نص من غير أرقام ما بيتغيّرش', () {
    expect(isolateMath('اكتب الكلمة'), 'اكتب الكلمة');
    expect(isolateMath(''), '');
  });

  test('تعبير من السيرفر بيتحفظ بترتيبه', () {
    const raw = 'أوجد قيمة التعبير: (١٫٣ + ٣٫٤٥) × ٨ − ٢٫٠٢ = ______';
    final out = isolateMath(raw);
    expect(out.contains('(١٫٣ + ٣٫٤٥)'), isTrue);
    expect(out.contains('× ٨ − ٢٫٠٢'), isTrue);
  });
}
