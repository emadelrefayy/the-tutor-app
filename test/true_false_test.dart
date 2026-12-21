import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/play/domain/round_state.dart';
import 'package:flutter_test/flutter_test.dart';

Question _tf(String id, {int correct = 0, int difficulty = 1}) => Question(
      id: id,
      subjectId: 'social_studies',
      grade: 4,
      unit: 'الوحدة الأولى',
      lesson: 'الدرس الأول',
      difficulty: difficulty,
      prompt: 'القاهرة عاصمة مصر.',
      options: const ['صح', 'خطأ'],
      correctIndex: correct,
      kind: QuestionKind.trueFalse,
    );

void main() {
  group('صح/خطأ', () {
    test('the type is read from the pack and is picked, not typed', () {
      expect(QuestionKind.fromKey('true_false'), QuestionKind.trueFalse);
      expect(QuestionKind.trueFalse.isPicked, isTrue);
      expect(QuestionKind.written.isPicked, isFalse);
    });

    test('a true statement answered صح counts as right', () {
      final round = RoundState(questions: [_tf('t1')]).copyWith(
        selected: 0,
        correct: 1,
      );
      expect(round.lastWasCorrect, isTrue);
      expect(round.correct, 1);
    });

    test('a false statement answered خطأ counts as right', () {
      final round = RoundState(questions: [_tf('t2', correct: 1)]).copyWith(
        selected: 1,
        correct: 1,
      );
      expect(round.lastWasCorrect, isTrue);
    });

    test('the wrong button counts as wrong', () {
      final round = RoundState(questions: [_tf('t3')]).copyWith(selected: 1);
      expect(round.lastWasCorrect, isFalse);
      expect(round.correct, 0);
    });

    test('a true/false question reaches a round in grade one', () {
      // Grade one allows no written questions, but صح/خطأ is a pick, so it
      // plays there exactly like a choice question.
      final pack = ContentPack(
        version: 1,
        label: 'test',
        schemaVersion: 1,
        publishedAt: DateTime.utc(2026, 12, 21),
        subjects: const [],
        characters: const [],
        questions: [
          Question(
            id: 'g1tf',
            subjectId: 'arabic',
            grade: 1,
            unit: '1',
            lesson: '1',
            term: 1,
            difficulty: 1,
            prompt: 'أمسك القلم بيدي.',
            options: const ['صح', 'خطأ'],
            correctIndex: 0,
            kind: QuestionKind.trueFalse,
          ),
        ],
      );
      expect(pack.playableFor(grade: 1, term: 1).map((q) => q.id),
          contains('g1tf'));
    });
  });
}
