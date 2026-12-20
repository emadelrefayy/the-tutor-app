import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/content/domain/curriculum.dart';
import 'package:flutter_test/flutter_test.dart';

/// A pack that holds one grade-five Arabic question and nothing for ICT.
ContentPack _pack() => ContentPack(
      version: 1,
      label: 'test',
      schemaVersion: 2,
      publishedAt: DateTime.utc(2026, 12, 20),
      subjects: const [
        Subject(id: 'arabic', name: 'عربي', characterId: ''),
        Subject(id: 'ict', name: 'تكنولوجيا المعلومات', characterId: ''),
      ],
      characters: const [],
      questions: const [
        Question(
          id: 'q1',
          subjectId: 'arabic',
          grade: 5,
          term: 2,
          unit: 'الوحدة الأولى',
          lesson: 'الدرس الأول',
          kind: QuestionKind.choice,
          difficulty: 2,
          prompt: 'سؤال',
          options: ['أ', 'ب'],
          correctIndex: 0,
          explanation: '',
          imagePath: null,
          acceptedAnswers: [],
        ),
      ],
    );

void main() {
  test('a subject with no questions is coming soon, not missing', () {
    final offerings = offeringsFor(_pack(), 5);

    final ictTermTwo = offerings.firstWhere(
      (o) => o.subjectId == 'ict' && o.term == 2,
    );
    expect(ictTermTwo.isComingSoon, isTrue);
    expect(ictTermTwo.questionCount, 0);
    expect(ictTermTwo.subjectName, 'تكنولوجيا المعلومات');

    final arabicTermTwo = offerings.firstWhere(
      (o) => o.subjectId == 'arabic' && o.term == 2,
    );
    expect(arabicTermTwo.isComingSoon, isFalse);
    expect(arabicTermTwo.questionCount, 1);

    final arabicTermOne = offerings.firstWhere(
      (o) => o.subjectId == 'arabic' && o.term == 1,
    );
    expect(arabicTermOne.isComingSoon, isTrue);
  });

  test('every grade lists each of its subjects for both terms', () {
    for (final grade in curriculumSubjects.keys) {
      final offerings = offeringsFor(_pack(), grade);
      expect(offerings.length, curriculumSubjects[grade]!.length * 2,
          reason: 'grade $grade');
      expect(offerings.map((o) => o.term).toSet(), {1, 2});
    }
  });

  test('grades one to three do not list science, social studies or ICT', () {
    for (final grade in [1, 2, 3]) {
      final ids = offeringsFor(_pack(), grade).map((o) => o.subjectId).toSet();
      expect(ids.contains('science'), isFalse);
      expect(ids.contains('social_studies'), isFalse);
      expect(ids.contains('ict'), isFalse);
    }
    final gradeSix =
        offeringsFor(_pack(), 6).map((o) => o.subjectId).toSet();
    expect(gradeSix.contains('ict'), isTrue);
  });
}
