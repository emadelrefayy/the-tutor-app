/// كود السيشن: ٦ حروف اللاعب بيقولها بالصوت أو يكتبها.
///
/// القواعد اللي الكود ماشي عليها:
/// - حروف إنجليزي كبيرة بس، عشان تبان واحدة في كل الأجهزة.
/// - مفيش حروف بتتلخبط في السمع أو الكتابة: شيلنا I و O (بتتلخبط مع 1 و 0)
///   وشيلنا P (بتتلخبط مع B في النطق العربي) وشيلنا U (بتتلخبط مع O في السمع).
/// - الطول ٦ حروف، والأبجدية ٢٢ حرف، يعني ٢٢^٦ ≈ ١١٣ مليون كود ممكن،
///   فمحدش يقدر يخمّن كود سيشن حد تاني.
library;

import 'dart:math';

class SessionCode {
  SessionCode._();

  /// الأبجدية المسموحة. أي حرف جديد هنا لازم يبقى واضح في السمع والكتابة.
  static const String alphabet = 'ABCDEFGHJKLMNQRSTVWXYZ';

  /// طول الكود.
  static const int length = 6;

  /// يعمل كود جديد. بناخد `Random` من برّه عشان الاختبارات تبقى ثابتة.
  static String generate([Random? random]) {
    final rng = random ?? Random.secure();
    final buffer = StringBuffer();
    for (var i = 0; i < length; i++) {
      buffer.write(alphabet[rng.nextInt(alphabet.length)]);
    }
    return buffer.toString();
  }

  /// يظبّط اللي اللاعب كتبه: يشيل المسافات والشرطات، ويكبّر الحروف،
  /// ويحوّل الحروف اللي ممكن يكون غلط فيها (0→O مرفوضة أصلاً، فبنشيلها).
  ///
  /// مثال: " a b-c d e f " → "ABCDEF"
  static String normalize(String input) {
    final cleaned = input
        .toUpperCase()
        .replaceAll(RegExp(r'[\s\-_]'), '')
        // اللاعب ممكن يكتب O أو I أو 0 أو 1 بالعادة، فبنحوّلهم للبديل الصح
        // لو الأبجدية فيها حرف قريب. هنا مفيش، فبنشيلهم ونرجّع الناقص.
        .replaceAll('O', '')
        .replaceAll('I', '')
        .replaceAll('0', '')
        .replaceAll('1', '');
    return cleaned;
  }

  /// هل النص ده كود سليم؟ (بعد التظبيط)
  static bool isValid(String input) {
    final code = normalize(input);
    if (code.length != length) return false;
    for (final rune in code.split('')) {
      if (!alphabet.contains(rune)) return false;
    }
    return true;
  }
}
