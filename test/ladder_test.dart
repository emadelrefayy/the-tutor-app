import 'dart:convert';
import 'dart:io';

import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/features/auth/domain/student_session.dart';
import 'package:exam_night/features/auth/presentation/auth_controller.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/content/presentation/content_pack_controller.dart';
import 'package:exam_night/features/ladder/data/ladder_remote_data_source.dart';
import 'package:exam_night/features/ladder/domain/ladder_state.dart';
import 'package:exam_night/features/ladder/presentation/ladder_controller.dart';
import 'package:exam_night/features/school/data/school_type_store.dart';
import 'package:exam_night/features/school/domain/school_type.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stands in for the two server calls. The test says what the server would say.
class _FakeLadder implements LadderRemoteDataSource {
  _FakeLadder({this.topped = true});

  final bool topped;
  int startCalls = 0;
  int topCalls = 0;
  List<Map<String, dynamic>>? lastAnswers;

  @override
  Future<LadderRules?> start(String token) async {
    startCalls++;
    return const LadderRules(
      runId: 'run-1',
      levelCount: 11,
      total: 500,
      hints: 2,
      difficulties: [1, 1, 1, 2, 2, 2, 2, 2, 3, 3, 3],
    );
  }

  @override
  Future<LadderResult?> top({
    required String token,
    required String runId,
    required List<Map<String, dynamic>> answers,
  }) async {
    topCalls++;
    lastAnswers = answers;
    return LadderResult(
      topped: topped,
      points: topped ? 165 : 0,
      bonus: topped ? 500 : 0,
      total: topped ? 665 : 0,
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

  /// A pack with enough choice questions at the three difficulties the ladder
  /// asks for: three easy, five medium, three hard.
  ContentPack ladderPack() {
    final questions = <Question>[];
    final plan = [1, 1, 1, 2, 2, 2, 2, 2, 3, 3, 3];
    for (var i = 0; i < plan.length; i++) {
      questions.add(Question(
        id: 'ladder-$i',
        subjectId: 'arabic',
        grade: 4,
        unit: '1',
        lesson: '1',
        difficulty: plan[i],
        prompt: 'سؤال $i',
        options: const ['أ', 'ب', 'ج'],
        correctIndex: 0,
      ));
    }
    return ContentPack(
      version: 1,
      label: 'ladder test',
      schemaVersion: 2,
      publishedAt: DateTime.utc(2026, 12, 21),
      subjects: pack.subjects,
      questions: questions,
      characters: pack.characters,
    );
  }

  ProviderContainer container(_FakeLadder fake, {int grade = 4}) {
    final c = ProviderContainer(overrides: [
      keyValueStoreProvider.overrideWithValue(store),
      currentSessionProvider.overrideWithValue(
        StudentSession(
          token: 't',
          studentId: 's',
          displayName: 'روما',
          grade: grade,
          signedInAt: DateTime.utc(2026, 12, 21),
        ),
      ),
      contentPackProvider.overrideWith((ref) async => ladderPack()),
      ladderRemoteProvider.overrideWithValue(fake),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('the ladder opens with eleven levels and two hints', () async {
    final fake = _FakeLadder();
    final c = container(fake);
    await c.read(contentPackProvider.future);

    final result = await c.read(ladderControllerProvider.notifier).start();
    expect(result, LadderStart.started);

    final run = c.read(ladderControllerProvider)!;
    expect(run.questions.length, 11);
    expect(run.hintsLeft, 2);
    expect(run.status, LadderStatus.running);
    expect(fake.startCalls, 1);
    expect(fake.topCalls, 0, reason: 'nothing is sent before the top');
  });

  test('a wrong answer stops the run and sends nothing', () async {
    final fake = _FakeLadder();
    final c = container(fake);
    await c.read(contentPackProvider.future);
    await c.read(ladderControllerProvider.notifier).start();

    final controller = c.read(ladderControllerProvider.notifier);
    final first = c.read(ladderControllerProvider)!.current!;
    final wrong = (first.correctIndex + 1) % first.options.length;
    await controller.answer(wrong);

    final run = c.read(ladderControllerProvider)!;
    expect(run.status, LadderStatus.failed);
    expect(fake.topCalls, 0, reason: 'a stopped ladder is never sent');
  });

  test('a skip counts as a wrong answer', () async {
    final fake = _FakeLadder();
    final c = container(fake);
    await c.read(contentPackProvider.future);
    await c.read(ladderControllerProvider.notifier).start();

    c.read(ladderControllerProvider.notifier).skip();
    expect(c.read(ladderControllerProvider)!.status, LadderStatus.failed);
    expect(fake.topCalls, 0);
  });

  test('two hints for the whole run, and no third', () async {
    final fake = _FakeLadder();
    final c = container(fake);
    await c.read(contentPackProvider.future);
    await c.read(ladderControllerProvider.notifier).start();

    final controller = c.read(ladderControllerProvider.notifier);
    controller.useHint();
    expect(c.read(ladderControllerProvider)!.hintsLeft, 1);

    // Move on to the next level: hints do not come back.
    final first = c.read(ladderControllerProvider)!.current!;
    await controller.answer(first.correctIndex);
    controller.next();
    controller.useHint();
    expect(c.read(ladderControllerProvider)!.hintsLeft, 0);

    controller.useHint();
    expect(c.read(ladderControllerProvider)!.hintsLeft, 0,
        reason: 'the third hint is refused');
  });

  test('answering all eleven right sends them once and pays the server figure',
      () async {
    final fake = _FakeLadder();
    final c = container(fake);
    await c.read(contentPackProvider.future);
    await c.read(ladderControllerProvider.notifier).start();

    final controller = c.read(ladderControllerProvider.notifier);
    for (var level = 0; level < 11; level++) {
      final question = c.read(ladderControllerProvider)!.current!;
      await controller.answer(question.correctIndex);
      final run = c.read(ladderControllerProvider)!;
      if (run.status == LadderStatus.running) controller.next();
    }

    final run = c.read(ladderControllerProvider)!;
    expect(run.status, LadderStatus.topped);
    expect(run.points, 165);
    expect(run.bonus, 500);
    expect(fake.topCalls, 1);
    expect(fake.lastAnswers?.length, 11);
  });

  test('a top the server refuses is not paid', () async {
    // The server is the only thing that decides money. If it says the run did
    // not top, the screen must not show a 500.
    final fake = _FakeLadder(topped: false);
    final c = container(fake);
    await c.read(contentPackProvider.future);
    await c.read(ladderControllerProvider.notifier).start();

    final controller = c.read(ladderControllerProvider.notifier);
    for (var level = 0; level < 11; level++) {
      final question = c.read(ladderControllerProvider)!.current!;
      await controller.answer(question.correctIndex);
      final run = c.read(ladderControllerProvider)!;
      if (run.status == LadderStatus.running) controller.next();
    }

    final run = c.read(ladderControllerProvider)!;
    expect(run.status, LadderStatus.failed);
    expect(run.bonus, 0);
    expect(fake.topCalls, 1);
  });
}
