/// عرض التعبيرات الرياضية جوه نص عربي من غير ما ترتيبها يتقلب.
///
/// المشكلة: «١٢ − ٥» جوه سطر عربي بتظهر «٥ − ١٢»، و«٢٠ ÷ ٤ =» بتظهر بترتيب
/// مقلوب — وده بيخلّي الطالب يحل سؤال غير اللي مكتوب. علامات العزل بالـUnicode
/// (LRI/PDI) مش كفاية مع الأرقام العربية-الهندية، لأن محرك الرسم بيقرر بنفسه.
///
/// الحل: تقسيم النص لمقاطع، وكل مقطع فيه أرقام/عمليات بيترسم كـ[TextSpan]
/// بـ`textDirection: TextDirection.ltr`. النص المنطوق (toPlainText) بيفضل زي
/// ما هو من غير أي حروف مخفية، والتعبير بيلف على السطور عادي لأنه TextSpan.
library;

import 'package:flutter/widgets.dart';

const String _mathChars = '0123456789٠١٢٣٤٥٦٧٨٩.,٫٬+-−×÷=<>≤≥%٪()_';

bool _isMathChar(String ch) =>
    _mathChars.contains(ch) || ch == ' ' || ch == '\u00a0';

bool _hasDigitOrOperator(String s) =>
    RegExp(r'[0-9٠-٩=+\-−×÷<>_%٪]').hasMatch(s);

/// مقطع من النص: رياضيات (يترسم LTR) أو نص عادي.
class MathSegment {
  const MathSegment(this.text, {required this.isMath});
  final String text;
  final bool isMath;
}

/// تقسيم النص لمقاطع رياضية وغير رياضية — **من غير ما يقطع كلمة عربية**.
///
/// القاعدة: النص بيتقسّم على حدود الكلمات. الكلمة اللي فيها رقم أو علامة
/// رياضية بتبقى مقطع رياضي (بيترسم LTR)، وغيرها مقطع عربي بيتكتب زي ما هو
/// في مقطع واحد — لأن تقطيع الكلمة العربية لحروف بيخليها تطلع منفصلة
/// («ا ل ت ع ب ي ر») وبلا وصل.
List<MathSegment> mathSegments(String text) {
  final segments = <MathSegment>[];
  if (text.isEmpty) return segments;

  // كل كلمة مع المسافات اللي بعدها، عشان إعادة الجمع ترجّع النص بالحرف.
  final parts = RegExp(r'\S+\s*|\s+').allMatches(text).map((m) => m[0]!).toList();

  final buffer = StringBuffer();
  bool? bufferIsMath;

  void flush() {
    if (buffer.isEmpty) return;
    segments.add(MathSegment(buffer.toString(), isMath: bufferIsMath ?? false));
    buffer.clear();
  }

  for (final part in parts) {
    final isMath = _hasDigitOrOperator(part);
    if (bufferIsMath == null || bufferIsMath == isMath) {
      bufferIsMath = isMath;
      buffer.write(part);
    } else {
      flush();
      bufferIsMath = isMath;
      buffer.write(part);
    }
  }
  flush();
  return segments;
}

/// [Text] جاهز: العربي باتجاهه، والتعبير الرياضي بـLTR.
///
/// [TextSpan] مفيهاش اتجاه لوحدها، فالتعبير بيترسم كـ[WidgetSpan] جواه
/// `Text(textDirection: ltr)`. ولو التعبير طويل (أطول من [_inlineLimit])،
/// بيتحطّ في سطر لوحده تحت النص العربي عشان يلف على السطور بدل ما يتقطع.
Widget mathText(String text, {TextStyle? style, TextAlign? textAlign}) {
  final segments = mathSegments(text);
  final math = segments.where((s) => s.isMath).toList();
  if (math.isEmpty) {
    return Text(text, style: style, textAlign: textAlign);
  }

  final longest = math.map((s) => s.text.length).reduce((a, b) => a > b ? a : b);
  if (longest > _inlineLimit) {
    final arabic = segments
        .where((s) => !s.isMath)
        .map((s) => s.text)
        .join(' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (arabic.isNotEmpty) Text(arabic, style: style, textAlign: textAlign),
        const SizedBox(height: 6),
        for (final segment in math)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              segment.text,
              style: style,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
            ),
          ),
      ],
    );
  }

  return Text.rich(
    TextSpan(
      children: [
        for (final segment in segments)
          if (segment.isMath)
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: Text(
                segment.text,
                style: style,
                textDirection: TextDirection.ltr,
              ),
            )
          else
            TextSpan(text: segment.text, style: style),
      ],
    ),
    style: style,
    textAlign: textAlign,
  );
}

/// أطول تعبير يتحطّ جوه السطر؛ الأطول منه بياخد سطر لوحده.
const int _inlineLimit = 18;
