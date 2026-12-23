// أسماء المواد من مكان واحد، وبتتبع نوع المدرسة.
//
// العيب اللي التست ده بيمنعه: كان فيه تلات نسخ من نفس الأسماء (السيرفر +
// study_plan.dart + characters_screen.dart)، وواحدة منهم كانت «دين» بدل
// «تربية دينية»؛ ومدرسة اللغات كانت بتشوف «رياضيات» وهي بتدرس Math.
import 'dart:io';

import 'package:exam_night/features/content/domain/curriculum.dart';
import 'package:exam_night/features/content/domain/subject_catalog.dart';
import 'package:exam_night/features/plan/domain/study_plan.dart';
import 'package:exam_night/features/school/domain/school_type.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('كل مواد المنهج ليها اسم في الكتالوج', () {
    for (final ids in curriculumSubjects.values) {
      for (final id in ids) {
        expect(subjectCatalog.containsKey(id), isTrue,
            reason: 'مادة في المنهج مالهاش اسم في الكتالوج: $id');
      }
    }
  });

  test('الحكومة: كل الأسماء عربي', () {
    const expected = {
      'arabic': 'عربي',
      'islamic_religion': 'تربية دينية',
      'math': 'رياضيات',
      'english': 'إنجليزي',
      'science': 'علوم',
      'social_studies': 'دراسات',
      'ict': 'كمبيوتر',
      'art': 'رسم',
    };
    for (final entry in expected.entries) {
      expect(subjectName(entry.key, SchoolType.government), entry.value);
    }
  });

  test('اللغات: الإنجليزي للست مواد، والعربي والدين عربي', () {
    const expected = {
      'math': 'Math',
      'science': 'Science',
      'social_studies': 'Social Studies',
      'ict': 'ICT',
      'english': 'English',
      'art': 'Art',
      'arabic': 'عربي',
      'islamic_religion': 'تربية دينية',
    };
    for (final entry in expected.entries) {
      expect(subjectName(entry.key, SchoolType.language), entry.value);
    }
  });

  test('جدول المذاكرة بيقرا نفس الأسماء', () {
    for (final subject in StudySubject.values) {
      expect(subject.labelFor(SchoolType.government),
          subjectName(subject.subjectId, SchoolType.government));
      expect(subject.labelFor(SchoolType.language),
          subjectName(subject.subjectId, SchoolType.language));
    }
    // «دراسات» في الجدول هي social_studies في المنهج، مش id تاني.
    expect(StudySubject.studies.subjectId, 'social_studies');
    expect(StudySubject.religion.subjectId, 'islamic_religion');
    expect(StudySubject.studies.labelFor(SchoolType.language), 'Social Studies');
    // العربي والدين عربي في اللغات كمان.
    expect(StudySubject.religion.labelFor(SchoolType.language), 'تربية دينية');
    expect(StudySubject.arabic.labelFor(SchoolType.language), 'عربي');
  });

  test('مادة مش في الكتالوج: اسم السيرفر، وبعدها الـid', () {
    expect(subjectName('general', SchoolType.government, fallback: 'عام'),
        'عام');
    expect(subjectName('general', SchoolType.language, fallback: 'عام'), 'عام');
    expect(subjectName('new_subject', SchoolType.language), 'new_subject');
  });

  test('مفيش اسم مادة مكتوب في أي شاشة — الكتالوج هو المصدر الوحيد', () {
    const names = [
      'رياضيات',
      'علوم',
      'دراسات',
      'إنجليزي',
      'كمبيوتر',
      'تكنولوجيا المعلومات',
      'تربية دينية',
      'رسم',
      'عربي',
    ];
    const screens = [
      'lib/features/plan/domain/study_plan.dart',
      'lib/features/plan/presentation/study_plan_screen.dart',
      'lib/features/plan/presentation/study_plan_card.dart',
      'lib/features/characters/presentation/characters_screen.dart',
      'lib/features/characters/presentation/characters_strip_card.dart',
      'lib/features/session/presentation/session_screens.dart',
      'lib/features/home/presentation/home_screen.dart',
      'lib/features/content/presentation/subject_picker_card.dart',
    ];
    for (final path in screens) {
      final text = File(path).readAsStringSync();
      for (final name in names) {
        // بين قوسين = نص بيتعرض، مش تعليق.
        expect(text.contains("'$name'"), isFalse,
            reason: '$path فيه اسم مادة مكتوب في الكود: $name');
      }
      expect(text.contains('_subjectLabel'), isFalse,
          reason: '$path لسه فيه نسخة قديمة من الأسماء');
    }
  });
}
