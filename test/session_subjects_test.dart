// مواد السيشن لازم تيجي من منهج الصف — مش قائمة مكتوبة في الكود.
//
// العيب اللي التست ده بيمنعه: شاشة إنشاء السيشن كان فيها ٣ مواد مكتوبة
// بإيدها، فطالب صف خامس مكانش يشوف غير عربي/رياضيات/علوم.
import 'dart:io';

import 'package:exam_night/features/content/domain/curriculum.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('عدد مواد كل صف زي المنهج (٤ للصفوف ١-٣، ٧ لصفوف ٤-٦)', () {
    for (final grade in [1, 2, 3]) {
      expect(curriculumSubjects[grade]!.length, 4, reason: 'صف $grade');
    }
    for (final grade in [4, 5, 6]) {
      expect(curriculumSubjects[grade]!.length, 7, reason: 'صف $grade');
    }
  });

  test('شاشة السيشن بتقرا المواد من المنهج ومفيش قائمة مكتوبة', () {
    final file = File('lib/features/session/presentation/session_screens.dart');
    final text = file.readAsStringSync();
    expect(text.contains('curriculumSubjects'), isTrue,
        reason: 'شاشة السيشن لازم تقرا مواد الصف من curriculumSubjects');
    // أي مادة مكتوبة بالحرف في الشاشة = قائمة مكتوبة بإيد، وممنوعة.
    for (final id in const [
      'math',
      'arabic',
      'science',
      'english',
      'islamic_religion',
      'social_studies',
      'ict',
    ]) {
      expect(text.contains("'$id'"), isFalse,
          reason: 'شاشة السيشن فيها مادة مكتوبة في الكود: $id');
    }
  });
}
