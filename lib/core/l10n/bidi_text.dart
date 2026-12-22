/// عزل التعبيرات الرياضية جوه النص العربي.
///
/// المشكلة: النص عربي (RTL) وجواه «٧ × ٨» أو «١٢ − ٥». علامات × − ÷ محايدة
/// (neutral) في Unicode، فالـbidi بيعيد ترتيب الأجزاء حوالين الأرقام، و«١٢ − ٥»
/// تظهر «٥ − ١٢» — سؤال مختلف تمامًا في الطرح والقسمة.
///
/// الحل: نحط كل مقطع فيه أرقام بين U+2066 (LRI) وU+2069 (PDI). العزل بيخلّي
/// المقطع يترسم زي ما هو مكتوب من غير ما يتأثر باتجاه النص العربي حواليه،
/// وده معيار Unicode للغرض ده بالظبط — مش قلب نص يدوي.
library;

const String _lri = '\u2066';
const String _pdi = '\u2069';

/// الأرقام (عربية-هندية ولاتينية) وما ينفعش يكون جوه التعبير.
const String _mathChars = '0123456789٠١٢٣٤٥٦٧٨٩.,٫٬+-−×÷=<>≤≥%٪():/÷';

bool _isMath(String ch) => _mathChars.contains(ch) || ch == ' ' || ch == '\u00a0';

bool _hasDigit(String s) => RegExp(r'[0-9٠-٩]').hasMatch(s);

/// بيحط العزل حوالين كل مقطع فيه أرقام، وبيرجّع النص زي ما هو لو مفيش أرقام.
String isolateMath(String text) {
  if (text.isEmpty) return text;
  final buffer = StringBuffer();
  final run = StringBuffer();

  void flush() {
    final chunk = run.toString();
    run.clear();
    if (chunk.isEmpty) return;
    // مسافة زيادة في الآخر بتفضل برّه العزل عشان الكلمة اللي بعدها ما تلزقش.
    final withoutTail = chunk.trimRight();
    final tail = chunk.substring(withoutTail.length);
    final head = withoutTail.substring(0, withoutTail.length - withoutTail.trimLeft().length);
    final trimmed = withoutTail.trimLeft();
    buffer.write(head);
    if (_hasDigit(trimmed)) {
      buffer.write(_lri);
      buffer.write(trimmed);
      buffer.write(_pdi);
    } else {
      buffer.write(trimmed);
    }
    buffer.write(tail);
  }

  for (final ch in text.split('')) {
    if (_isMath(ch)) {
      run.write(ch);
    } else {
      flush();
      buffer.write(ch);
    }
  }
  flush();
  return buffer.toString();
}
