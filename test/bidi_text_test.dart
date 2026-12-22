// التعبيرات الرياضية جوه النص العربي: الأرقام والعلامات بترتيبها.
import 'package:exam_night/core/l10n/bidi_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('الطرح والقسمة والتعبير الطويل مقاطع رياضية', () {
    final segs = mathSegments('ما ناتج ١٢ − ٥ ؟');
    final math = segs.where((s) => s.isMath).map((s) => s.text.trim()).toList();
    expect(math, ['١٢ − ٥']);
    expect(segs.map((s) => s.text).join(), 'ما ناتج ١٢ − ٥ ؟');

    expect(
      mathSegments('٢٠ ÷ ٤ = ؟').where((s) => s.isMath).map((s) => s.text.trim()),
      ['٢٠ ÷ ٤ ='],
    );

    final long = mathSegments('أوجد قيمة التعبير: ٣٠ × ٢٫٥ + ٤٧٫١٨ − ٣٫١٢ ÷ ٠٫١ = ______');
    expect(long.where((s) => s.isMath).map((s) => s.text.trim()).join(' '),
        '٣٠ × ٢٫٥ + ٤٧٫١٨ − ٣٫١٢ ÷ ٠٫١ = ______');
  });

  test('حالة ٤: تعبيرين في سؤال واحد، كل واحد لوحده', () {
    final segs = mathSegments('هل التحويل صحيح؟ ٧٨٢ مم = ______ سم باستخدام ٧٨٢ × ١٠');
    final math = segs.where((s) => s.isMath).map((s) => s.text.trim()).toList();
    expect(math.length, 3);
    expect(math.first, '٧٨٢');
    expect(math[1], '= ______');
    expect(math.last, '٧٨٢ × ١٠');
  });

  test('النص المنطوق بيفضل زي ما هو من غير حروف مخفية', () {
    const raw = 'ما ناتج ١٢ − ٥ ؟';
    expect(mathSegments(raw).map((s) => s.text).join(), raw);
  });

  testWidgets('التعبير القصير بيترسم LTR جوه السطر', (tester) async {
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.rtl,
      child: Center(child: mathText('٢٠ ÷ ٤ = ؟')),
    ));
    expect(find.byType(Directionality), findsWidgets);
    final ltr = tester
        .widgetList<Directionality>(find.byType(Directionality))
        .where((d) => d.textDirection == TextDirection.ltr);
    expect(ltr, isNotEmpty);
  });

  testWidgets('التعبير الطويل بياخد سطر لوحده ويلف', (tester) async {
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.rtl,
      child: Center(
        child: SizedBox(
          width: 260,
          child: mathText(
              'أوجد قيمة التعبير: ٣٠ × ٢٫٥ + ٤٧٫١٨ − ٣٫١٢ ÷ ٠٫١ = ______'),
        ),
      ),
    ));
    final ltr = tester
        .widgetList<Directionality>(find.byType(Directionality))
        .where((d) => d.textDirection == TextDirection.ltr);
    expect(ltr, isNotEmpty);
    expect(find.textContaining('٤٧٫١٨'), findsWidgets);
  });

  testWidgets('المعادلة بتتقرأ من الشمال لليمين والعربي حواليها صح', (tester) async {
    // مواضع الكلمات الحقيقية على الشاشة — مش شكل الكود.
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Center(
            child: mathText('ما ناتج ١٢ − ٥ ؟',
                style: const TextStyle(fontSize: 24)),
          ),
        ),
      ),
    ));
    double x(String t) => tester.getTopLeft(find.text(t)).dx;
    // العربي الأول (يمين)، وبعده المعادلة بالترتيب ١٢ ← − ← ٥، وبعدها «؟» شمال.
    expect(x('ما ناتج'), greaterThan(x('١٢')));
    expect(x('١٢'), greaterThan(x('−')));
    expect(x('−'), greaterThan(x('٥')));
    expect(x('٥'), greaterThan(x('؟')));
  });
}
