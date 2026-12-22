// مبدأ ثابت: تقسيم النص ما بيغيّرش حرف واحد، وما بيقطعش كلمة عربية.
import 'dart:convert';
import 'dart:io';

import 'package:exam_night/core/l10n/bidi_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('١٠٠ سؤال حقيقي: الجمع بيرجّع النص الأصلي بالحرف', () {
    final raw = jsonDecode(
        File('test/fixtures_100_prompts.json').readAsStringSync()) as List;
    final prompts = raw.cast<String>();
    expect(prompts.length, 100);
    for (final prompt in prompts) {
      final joined = mathSegments(prompt).map((s) => s.text).join();
      expect(joined, prompt, reason: 'اتغيّر: $prompt');
    }
  });

  test('كل علامة رياضية بتظهر مرة واحدة بعددها في النص الخام', () {
    final raw = jsonDecode(
        File('test/fixtures_100_prompts.json').readAsStringSync()) as List;
    const ops = ['=', '+', '−', '×', '÷', '<', '>'];
    for (final prompt in raw.cast<String>()) {
      final rendered = mathSegments(prompt).map((s) => s.text).join();
      for (final op in ops) {
        final before = op.allMatches(prompt).length;
        final after = op.allMatches(rendered).length;
        expect(after, before, reason: '$op اتكرر أو ضاع في: $prompt');
      }
    }
  });

  test('مفيش قطع جوه كلمة عربية', () {
    final raw = jsonDecode(
        File('test/fixtures_100_prompts.json').readAsStringSync()) as List;
    final letter = RegExp(r'[\u0621-\u064A]');
    for (final prompt in raw.cast<String>()) {
      var index = 0;
      for (final segment in mathSegments(prompt)) {
        index += segment.text.length;
        if (index >= prompt.length) break;
        // الحد بين مقطعين: لو الحرف اللي قبل واللي بعد الاتنين عرب — يبقى
        // الكلمة اتقطعت في نصها.
        final before = prompt[index - 1];
        final after = prompt[index];
        expect(letter.hasMatch(before) && letter.hasMatch(after), isFalse,
            reason: 'اتقطعت جوه كلمة: $prompt');
      }
    }
  });
}
