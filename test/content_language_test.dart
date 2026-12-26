// The school type decides which maths and science a student sees, and the pack
// must never hand a language school the Arabic maths just because it arrived
// first — nor take a subject away when its English bank has not landed.

import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/school/domain/school_type.dart';
import 'package:flutter_test/flutter_test.dart';

Question _q(String id, String subject, int grade, String lang,
        [int term = 1]) =>
    Question(
      id: id,
      subjectId: subject,
      grade: grade,
      unit: '',
      lesson: '',
      term: term,
      difficulty: 1,
      prompt: 'p',
      options: const ['a', 'b'],
      correctIndex: 0,
      lang: lang,
    );

ContentPack _pack(List<Question> questions) => ContentPack(
      version: 1,
      label: 't',
      schemaVersion: 2,
      publishedAt: DateTime.utc(2026),
      subjects: const [],
      questions: questions,
      characters: const [],
      grade: 4,
    );

void main() {
  final questions = [
    _q('m-ar', 'math', 4, 'ar'),
    _q('m-en', 'math', 4, 'en'),
    _q('s-ar', 'science', 4, 'ar'),
    _q('a-ar', 'arabic', 4, 'ar'),
    _q('e-en', 'english', 4, 'en'),
    _q('sci-g5-ar', 'science', 5, 'ar'),
  ];

  test('a government school sees maths and science in Arabic only', () {
    final seen = _pack(questions).forSchool(SchoolType.government);
    expect(seen.questions.map((q) => q.id), containsAll(['m-ar', 's-ar']));
    expect(seen.questions.map((q) => q.id), isNot(contains('m-en')));
    // Other subjects are the same for both school types.
    expect(seen.questions.map((q) => q.id), containsAll(['a-ar', 'e-en']));
  });

  test('a language school sees the English maths, not both', () {
    final seen = _pack(questions).forSchool(SchoolType.language);
    expect(seen.questions.map((q) => q.id), contains('m-en'));
    expect(seen.questions.map((q) => q.id), isNot(contains('m-ar')));
    // No English science in this pack: the Arabic one stands in rather than
    // leaving the subject empty.
    expect(seen.questions.map((q) => q.id), contains('s-ar'));
  });

  test('the stand-in is named, so the screen can say why', () {
    final seen = _pack(questions).forSchool(SchoolType.language);
    expect(seen.isArabicStandIn('science', 4, 1), isTrue);
    expect(seen.isArabicStandIn('math', 4, 1), isFalse);
    expect(seen.isArabicStandIn('arabic', 4, 1), isFalse);
  });

  // الخلل اللي اتصلّح: مادة لها إنجليزي في الترم الأول ومفيش في التاني كانت
  // بتختفي خالص من الترم التاني، و٩٥٠ سؤال في صف خامسة كانوا بيتخفوا.
  test('English in one term does not remove the subject from the other term',
      () {
    final twoTerms = [
      _q('m-t1-en', 'math', 5, 'en', 1),
      _q('m-t2-ar', 'math', 5, 'ar', 2),
      _q('s-t1-en', 'science', 5, 'en', 1),
      _q('s-t2-ar', 'science', 5, 'ar', 2),
    ];
    final seen = _pack(twoTerms).forSchool(SchoolType.language);
    expect(seen.questionsFor(grade: 5, subjectId: 'math', term: 2).length, 1);
    expect(seen.questionsFor(grade: 5, subjectId: 'science', term: 2).length, 1);
    expect(seen.questionsFor(grade: 5, subjectId: 'math', term: 1).length, 1);
    expect(seen.isArabicStandIn('math', 5, 2), isTrue);
    expect(seen.isArabicStandIn('math', 5, 1), isFalse);
  });

  test('the school filter keeps the pack it was given', () {
    final seen = _pack(questions).forSchool(SchoolType.government);
    expect(seen.grade, 4);
    expect(seen.version, 1);
  });

  test('a question with no language in the pack reads as Arabic', () {
    final question = Question.fromJson(const {
      'id': 'x',
      'subject_id': 'math',
      'grade': 4,
      'unit': '',
      'lesson': '',
      'difficulty': 1,
      'prompt': 'p',
      'options': ['a', 'b'],
      'correct_index': 0,
    });
    expect(question.lang, 'ar');
  });
}
