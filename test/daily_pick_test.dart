// «تحدي اليوم» لازم يفتح لكل الصفوف: مادة مالهاش أسئلة في الصف بتتخطى بدل
// ما توقّع الزرار، والقفل من الإعدادات بيشيل المادة.
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:flutter_test/flutter_test.dart';

Question _q(String id, String subject, int grade, [int term = 1]) => Question(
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
    );

ContentPack _pack(List<Question> questions) => ContentPack(
      version: 1,
      label: 't',
      schemaVersion: 2,
      publishedAt: DateTime.utc(2026),
      subjects: const [],
      questions: questions,
      characters: const [],
      grade: 1,
    );

void main() {
  final pack = _pack([
    _q('ar1', 'arabic', 1),
    _q('ma1', 'math', 1),
    _q('ar2', 'arabic', 1, 2),
  ]);

  test('a subject with no questions for the grade is skipped, not fatal', () {
    final picked = pack.dailyPick(1, ['arabic', 'math', 'science', 'ict']);
    expect(picked.map((q) => q.id), ['ar1', 'ma1']);
  });

  test('a locked subject stays out of the challenge', () {
    final picked = pack.dailyPick(1, ['arabic', 'math'], locked: {'math'});
    expect(picked.map((q) => q.id), ['ar1']);
  });

  test('no subject list at all gives an empty challenge, not a crash', () {
    expect(pack.dailyPick(1, const []), isEmpty);
  });

  test('a grade with nothing in the pack gives an empty challenge', () {
    expect(pack.dailyPick(5, ['arabic', 'math']), isEmpty);
  });
}
