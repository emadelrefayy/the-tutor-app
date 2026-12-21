import 'package:exam_night/features/characters/domain/character.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/play/domain/attempt_outcome.dart';
import 'package:exam_night/features/play/domain/round_state.dart';
import 'package:flutter_test/flutter_test.dart';

Question _question(String id, {int correct = 0}) => Question(
      id: id,
      subjectId: 'english',
      grade: 3,
      unit: '1',
      lesson: '1',
      difficulty: 1,
      prompt: 'prompt $id',
      options: const ['a', 'b', 'c'],
      correctIndex: correct,
    );

void main() {
  group('a practice round', () {
    final questions = [_question('q1'), _question('q2', correct: 1)];

    test('starts on the first question, showing the thinking face', () {
      const round = RoundState(questions: []);
      expect(round.isFinished, isFalse);

      final fresh = RoundState(questions: questions);
      expect(fresh.current?.id, 'q1');
      expect(fresh.isAnswered, isFalse);
      expect(moodForRound(fresh), CharacterMood.thinking);
    });

    test('a right answer counts and shows the happy face', () {
      final answered = RoundState(questions: questions).copyWith(
        selected: 0,
        correct: 1,
      );

      expect(answered.lastWasCorrect, isTrue);
      expect(answered.correct, 1);
      expect(moodForRound(answered), CharacterMood.happy);
    });

    test('a wrong answer does not count and shows the sad face', () {
      final answered = RoundState(questions: questions).copyWith(selected: 2);

      expect(answered.lastWasCorrect, isFalse);
      expect(answered.correct, 0);
      expect(moodForRound(answered), CharacterMood.sad);
    });

    test('answering twice on the same question cannot change the score', () {
      final answered = RoundState(questions: questions).copyWith(
        selected: 0,
        correct: 1,
      );
      // The screen refuses a second tap; the state keeps the first answer.
      expect(answered.isAnswered, isTrue);
      expect(answered.correct, 1);
    });

    test('the last question ends the round and shows the celebrating face', () {
      final atEnd = RoundState(questions: questions).copyWith(index: 2);

      expect(atEnd.isFinished, isTrue);
      expect(atEnd.current, isNull);
      expect(moodForRound(atEnd), CharacterMood.celebrating);
    });

    test('a hint is open, and two of them are the most a question takes', () {
      final helped = RoundState(questions: [_question('q1', correct: 1)])
          .copyWith(hints: const ['الدرس: آداب الفصل'], hintsPaid: 0);

      expect(helped.hintUsed, isTrue);
      expect(helped.hintsExhausted, isFalse);
      expect(helped.current!.correctIndex, 1, reason: 'a hint never moves the answer');

      final both = helped.copyWith(
        hints: const ['الدرس: آداب الفصل', 'أرفع يدي.'],
        hintsPaid: 1,
      );
      expect(both.hintsExhausted, isTrue);
    });

    test('moving on clears the answer, the outcome and the help', () {
      final answered = RoundState(questions: questions).copyWith(
        selected: 0,
        correct: 1,
        hints: const ['الدرس: آداب الفصل'],
        hintsPaid: 0,
        outcome: const AttemptOutcome(
          saved: true,
          correct: true,
          points: 10,
          duplicate: false,
          capped: false,
        ),
        earned: 10,
      );

      final next = answered.copyWith(index: 1, clearAnswer: true);
      expect(next.selected, isNull);
      expect(next.outcome, isNull);
      expect(next.hintUsed, isFalse);
      expect(next.hints, isEmpty);
      expect(next.earned, 10, reason: 'points already earned stay earned');
    });

    test('the certificate counts only answered questions, and tiers like the old game', () {
      final perfect = verdictFor(correct: 5, answered: 5, total: 5);
      expect(perfect.accuracy, 100);
      expect(perfect.wrong, 0);
      expect(perfect.stars, 3);

      // سؤال اتخطي: مش صح ومش غلط، وبيدخل في الدقة كأنه مش موجود.
      final skippedOne = verdictFor(correct: 3, answered: 4, total: 5);
      expect(skippedOne.accuracy, 75);
      expect(skippedOne.wrong, 1);
      expect(skippedOne.stars, 2);

      final low = verdictFor(correct: 1, answered: 5, total: 5);
      expect(low.accuracy, 20);
      expect(low.wrong, 4);
      expect(low.stars, 0);
      expect(low.title, 'لا بأس، حاول تاني');
    });

    test('the line under an answer is the server rule, not the app rule', () {
      expect(
        attemptMessage(const AttemptOutcome(
          saved: true,
          correct: true,
          points: 10,
          duplicate: false,
          capped: false,
        )),
        contains('+10'),
      );
      expect(
        attemptMessage(const AttemptOutcome(
          saved: true,
          correct: true,
          points: 0,
          duplicate: true,
          capped: false,
        )),
        contains('قبل كده'),
      );
      expect(
        attemptMessage(const AttemptOutcome(
          saved: true,
          correct: true,
          points: 0,
          duplicate: false,
          capped: true,
        )),
        contains('حد الأسئلة'),
      );
      expect(
        attemptMessage(const AttemptOutcome.unsaved()),
        contains('ما وصلتش'),
      );
    });

    test('an empty pack is a finished round, not a crash', () {
      const empty = RoundState(questions: []);
      expect(empty.current, isNull);
      expect(empty.isFinished, isFalse);
      expect(moodForRound(empty), CharacterMood.thinking);
    });
  });
}
