import 'package:exam_night/features/content/domain/subject_catalog.dart';
import 'package:exam_night/features/content/presentation/subject_icon.dart';
import 'package:exam_night/features/content/presentation/subject_icon_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// حارس ضد الرجوع للاحتياطي: أي مادة في الكتالوج لازم تتعرض بصورتها
/// (`assets/subjects/...`)، مش برمز Material. لو صورة مش متحمّلة أو الاسم
/// غلط، التست ده بيفشل قبل ما الصور توصل للعماد.
void main() {
  testWidgets('SubjectIcon بيعرض صورة كل مادة مش رمز Material', (tester) async {
    for (final id in subjectCatalog.keys) {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: Center(child: SubjectIcon(id)))),
      );
      expect(find.byType(Image), findsOneWidget,
          reason: '$id اتعرض برمز Material بدل الصورة');
      expect(find.byType(Icon), findsNothing,
          reason: '$id اتعرض برمز Material بدل الصورة');
      final image = tester.widget<Image>(find.byType(Image));
      expect((image.image as AssetImage).assetName, subjectCatalog[id]!.asset,
          reason: '$id بيشاور على صورة غلط');
    }
  });

  testWidgets('SubjectIconButton بيعرض صورة المادة كمان', (tester) async {
    for (final id in subjectCatalog.keys) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SubjectIconButton(subjectId: id, size: 64, label: id),
            ),
          ),
        ),
      );
      expect(find.byType(Image), findsOneWidget,
          reason: '$id اتعرض برمز Material بدل الصورة');
      expect(find.byType(Icon), findsNothing,
          reason: '$id اتعرض برمز Material بدل الصورة');
    }
  });
}
