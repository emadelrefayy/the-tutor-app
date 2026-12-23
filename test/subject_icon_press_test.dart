// تست حركة أيقونة المادة مع اللمس (طلب عماد ٢٣/١٢).
//
// اللي بنثبته هنا:
// ١. الأيقونة بتنضغط فعلًا لما الطالب يدوس (مش ساكنة).
// ٢. بتنفرد أفقيًا وتنضغط رأسيًا (squash) — مش تصغير عادي.
// ٣. بترجع بالظبط للحالة الأصلية بعد ما يسيب.
// ٤. مدة الحركة في المدى المطلوب (١٥٠–٢٥٠ مللي).
// ٥. اللمعة بتتحرك مع اللمس.

import 'package:exam_night/features/content/presentation/subject_icon_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SubjectIconButton(
            subjectId: 'arabic',
            size: 64,
            label: 'عربي',
            onTap: () {},
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// أبعاد الشكل الحالي من مصفوفة التحويل.
({double sx, double sy}) _scale(WidgetTester tester) {
  final t = tester.widget<Transform>(find.byKey(SubjectIconButton.pressKey));
  final m = t.transform;
  return (sx: m.storage[0], sy: m.storage[5]);
}

Alignment _glossAlignment(WidgetTester tester) {
  final a = tester.widget<Align>(find.byKey(SubjectIconButton.glossKey));
  return a.alignment as Alignment;
}

void main() {
  testWidgets('الأيقونة بتنضغط وبتفرد وترجع لمكانها', (tester) async {
    await _pump(tester);

    final rest = _scale(tester);
    expect(rest.sx, moreOrLessEquals(1.0, epsilon: 0.001));
    expect(rest.sy, moreOrLessEquals(1.0, epsilon: 0.001));

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(SubjectIconButton)),
    );
    // onTapDown بيتبعت بعد ما الـtap recognizer يحسم (~١٠٠ مللي)،
    // فبنستنى الضغط يكمل بعدها.
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 120));

    final pressed = _scale(tester);
    // انضغاط رأسي حقيقي.
    expect(pressed.sy, lessThan(0.99));
    // وانفراد أفقي (squash) — مش تصغير متساوي.
    expect(pressed.sx, greaterThan(1.01));

    await gesture.up();
    await tester.pumpAndSettle();

    final after = _scale(tester);
    expect(after.sx, moreOrLessEquals(1.0, epsilon: 0.001));
    expect(after.sy, moreOrLessEquals(1.0, epsilon: 0.001));
  });

  testWidgets('اللمعة بتتحرك مع اللمس', (tester) async {
    await _pump(tester);
    final before = _glossAlignment(tester);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(SubjectIconButton)),
    );
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 120));
    final during = _glossAlignment(tester);
    expect(during, isNot(equals(before)));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(_glossAlignment(tester), equals(before));
  });

  testWidgets('مدد الحركة في المدى المطلوب', (tester) async {
    final press = SubjectIconButton.pressDuration.inMilliseconds;
    final release = SubjectIconButton.releaseDuration.inMilliseconds;
    expect(press, greaterThanOrEqualTo(150));
    expect(press, lessThanOrEqualTo(250));
    expect(release, greaterThanOrEqualTo(150));
    expect(release, lessThanOrEqualTo(250));
  });
}
