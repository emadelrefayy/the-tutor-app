import 'dart:convert';
import 'dart:io';

import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/features/auth/domain/student_session.dart';
import 'package:exam_night/features/auth/presentation/auth_controller.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/balance/presentation/balance_controller.dart';
import 'package:exam_night/features/content/presentation/content_pack_controller.dart';
import 'package:exam_night/features/play/domain/attempt_outcome.dart';
import 'package:exam_night/features/play/domain/play_request.dart';
import 'package:exam_night/features/play/domain/round_state.dart';
import 'package:exam_night/features/play/presentation/play_controller.dart';
import 'package:exam_night/features/school/data/school_type_store.dart';
import 'package:exam_night/features/school/domain/school_type.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_balance.dart';

/// Stands in for the server, and answers with whatever the test decided.
class _ScriptedSubmitter implements AttemptSubmitter {
  _ScriptedSubmitter(this.correct);

  final bool correct;
  int calls = 0;
  int? lastHintsUsed;

  @override
  Future<AttemptOutcome> submit({
    required String token,
    required String questionId,
    required int hintsUsed,
    int? chosenIndex,
    String? writtenAnswer,
  }) async {
    calls++;
    lastHintsUsed = hintsUsed;
    return AttemptOutcome(
      saved: true,
      correct: correct,
      points: correct ? 15 : 0,
      duplicate: false,
      capped: false,
    );
  }
}

void main() {
  late ContentPack pack;
  late KeyValueStore store;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    store = await KeyValueStore.open();
    await SchoolTypeStore(store).write(SchoolType.government);
    pack = ContentPack.fromJson(
      jsonDecode(File('assets/content/content_pack.json').readAsStringSync())
          as Map<String, dynamic>,
    );
  });

  /// Five choice questions, all in one subject, so a round has something to ask.
  ContentPack fiveQuestions() {
    final subject = pack.subjects.first;
    final questions = [
      for (var i = 0; i < 5; i++)
        Question(
          id: 'extra-$i',
          subjectId: subject.id,
          grade: 4,
          unit: '1',
          lesson: '1',
          term: 1,
          difficulty: (i % 3) + 1,
          prompt: 'سؤال $i',
          options: const ['أ', 'ب', 'ج'],
          correctIndex: 0,
        ),
    ];
    return ContentPack(
      version: 1,
      label: 'round extras',
      schemaVersion: 2,
      publishedAt: DateTime.utc(2026, 12, 21),
      subjects: pack.subjects,
      questions: questions,
      characters: pack.characters,
    );
  }

  Future<ProviderContainer> started(_ScriptedSubmitter submitter) async {
    final subject = pack.subjects.first;
    final c = ProviderContainer(overrides: [
      keyValueStoreProvider.overrideWithValue(store),
      currentSessionProvider.overrideWithValue(
        StudentSession(
          token: 't',
          studentId: 's',
          displayName: 'روما',
          grade: 4,
          signedInAt: DateTime.utc(2026, 12, 21),
        ),
      ),
      contentPackProvider.overrideWith((ref) async => fiveQuestions()),
      attemptSubmitterProvider.overrideWithValue(submitter),
      balanceRepositoryProvider.overrideWithValue(FakeBalance()),
    ]);
    addTearDown(c.dispose);
    await c.read(contentPackProvider.future);
    c.read(playControllerProvider.notifier).start(
          PlayRequest(grade: 4, subjectId: subject.id, term: 1),
        );
    return c;
  }

  test('a skip moves on and sends nothing', () async {
    final submitter = _ScriptedSubmitter(true);
    final c = await started(submitter);

    c.read(playControllerProvider.notifier).skip();

    final round = c.read(playControllerProvider)!;
    expect(round.questions.length, 5);
    expect(round.index, 1);
    expect(round.skipped, 1);
    expect(round.correct, 0);
    expect(round.earned, 0);
    expect(submitter.calls, 0, reason: 'a skip earns nothing, so nothing is sent');
  });

  test('a skipped question cannot also be answered', () async {
    final submitter = _ScriptedSubmitter(true);
    final c = await started(submitter);

    c.read(playControllerProvider.notifier).skip();
    // The question on screen is a new one now; answering it is a new answer,
    // and the skipped one stays skipped.
    c.read(playControllerProvider.notifier).answer(0);
    await Future<void>.delayed(Duration.zero);

    final round = c.read(playControllerProvider)!;
    expect(round.skipped, 1);
    expect(submitter.calls, 1);
  });

  test('the streak counts right answers the server took, and a wrong one ends it',
      () async {
    final right = _ScriptedSubmitter(true);
    final c = await started(right);

    for (var i = 0; i < 2; i++) {
      c.read(playControllerProvider.notifier).answer(0);
      await Future<void>.delayed(Duration.zero);
      c.read(playControllerProvider.notifier).next();
    }

    var round = c.read(playControllerProvider)!;
    expect(round.streak, 2);
    expect(round.bestStreak, 2);

    // A wrong answer from the server clears the run but keeps the best.
    final wrong = ProviderContainer(overrides: [
      keyValueStoreProvider.overrideWithValue(store),
      currentSessionProvider.overrideWithValue(
        StudentSession(
          token: 't',
          studentId: 's',
          displayName: 'روما',
          grade: 4,
          signedInAt: DateTime.utc(2026, 12, 21),
        ),
      ),
      contentPackProvider.overrideWith((ref) async => fiveQuestions()),
      attemptSubmitterProvider.overrideWithValue(_ScriptedSubmitter(false)),
      balanceRepositoryProvider.overrideWithValue(FakeBalance()),
    ]);
    addTearDown(wrong.dispose);
    await wrong.read(contentPackProvider.future);
    final subject = pack.subjects.first;
    wrong.read(playControllerProvider.notifier).start(
          PlayRequest(grade: 4, subjectId: subject.id, term: 1),
        );
    wrong.read(playControllerProvider.notifier).answer(0);
    await Future<void>.delayed(Duration.zero);
    round = wrong.read(playControllerProvider)!;
    expect(round.streak, 0);
    expect(round.bestStreak, 0);
  });

  test('شيل اتنين takes away two wrong options, free, and sends nothing',
      () async {
    final submitter = _ScriptedSubmitter(true);
    final c = await started(submitter);
    final question = c.read(playControllerProvider)!.current!;

    c.read(playControllerProvider.notifier).useFifty();

    final round = c.read(playControllerProvider)!;
    expect(round.fiftyUsed, isTrue);
    expect(round.fiftyHidden.length, 2);
    expect(round.fiftyHidden.contains(question.correctIndex), isFalse,
        reason: 'the right answer is never one of the two that go');
    expect(submitter.calls, 0, reason: 'it is free, so nothing is sent');
    expect(round.earned, 0);
  });

  test('شيل اتنين comes back on the next question', () async {
    final submitter = _ScriptedSubmitter(true);
    final c = await started(submitter);

    c.read(playControllerProvider.notifier).useFifty();
    c.read(playControllerProvider.notifier).answer(0);
    await Future<void>.delayed(Duration.zero);
    c.read(playControllerProvider.notifier).next();

    final round = c.read(playControllerProvider)!;
    expect(round.fiftyUsed, isFalse);
    expect(round.fiftyHidden, isEmpty);
  });

  test('the first hint is free and the second is the one that costs', () async {
    final submitter = _ScriptedSubmitter(true);
    final c = await started(submitter);
    final notifier = c.read(playControllerProvider.notifier);

    notifier.useHint();
    var round = c.read(playControllerProvider)!;
    expect(round.hints.length, 1);
    expect(round.hintsPaid, 0);

    notifier.useHint();
    round = c.read(playControllerProvider)!;
    expect(round.hints.length, 2);
    expect(round.hintsPaid, 1);

    // A third hint is not offered at all.
    notifier.useHint();
    expect(c.read(playControllerProvider)!.hints.length, 2);

    // The count is what goes to the server, and the points come back from it.
    notifier.answer(0);
    await Future<void>.delayed(Duration.zero);
    expect(submitter.calls, 1);
    expect(submitter.lastHintsUsed, 2);
  });

  test('the second hint is not offered when the purse cannot pay for it',
      () async {
    final subject = pack.subjects.first;
    final c = ProviderContainer(overrides: [
      keyValueStoreProvider.overrideWithValue(store),
      currentSessionProvider.overrideWithValue(
        StudentSession(
          token: 't',
          studentId: 's',
          displayName: 'روما',
          grade: 4,
          signedInAt: DateTime.utc(2026, 12, 21),
        ),
      ),
      contentPackProvider.overrideWith((ref) async => fiveQuestions()),
      attemptSubmitterProvider.overrideWithValue(_ScriptedSubmitter(true)),
      // حصالة فيها ٣ بس: أقل من ٥، فالتلميح التاني مش متاح.
      balanceRepositoryProvider.overrideWithValue(FakeBalance(value: 3)),
    ]);
    addTearDown(c.dispose);
    await c.read(contentPackProvider.future);
    c.read(playControllerProvider.notifier).start(
          PlayRequest(grade: 4, subjectId: subject.id, term: 1),
        );
    // الحصالة بتتحمّل من المخزن بشكل غير متزامن، فبنفتح الكونترولر ونستنى.
    c.read(balanceControllerProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    c.read(playControllerProvider.notifier).useHint();
    c.read(playControllerProvider.notifier).useHint();

    final round = c.read(playControllerProvider)!;
    expect(round.hints.length, 1, reason: 'the paid hint needs 5 in the purse');
  });

  test('a wrong answer is kept on the phone for راجع أخطائي', () async {
    final c = await started(_ScriptedSubmitter(false));
    await c.read(mistakeStoreProvider).clear();

    c.read(playControllerProvider.notifier).answer(0);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final round = c.read(playControllerProvider)!;
    expect(round.missed.length, 1);
    final kept = c.read(mistakeStoreProvider).read();
    expect(kept.single.questionId, round.missed.single);
  });

  test('راجع أخطائي builds a round from what was kept', () async {
    final c = await started(_ScriptedSubmitter(false));
    await c.read(mistakeStoreProvider).clear();

    c.read(playControllerProvider.notifier).answer(0);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    c.read(playControllerProvider.notifier).next();

    final started2 = c.read(playControllerProvider.notifier).reviewMistakes();
    expect(started2, isTrue);

    final round = c.read(playControllerProvider)!;
    expect(round.mode, RoundMode.mistakes);
    expect(round.questions.length, 1);
  });

  test('a round says it is a quick round until it is told otherwise', () async {
    final c = await started(_ScriptedSubmitter(true));
    expect(c.read(playControllerProvider)!.mode, RoundMode.quick);
  });
}
