import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../content/domain/content_pack.dart';
import '../../content/presentation/content_pack_controller.dart';
import '../../goal/presentation/daily_goal_controller.dart';
import '../data/ladder_remote_data_source.dart';
import '../domain/ladder_state.dart';

/// Why a ladder did or did not start.
enum LadderStart {
  started,

  /// The phone has no pack at all yet.
  noPack,

  /// The pack on the phone has fewer than eleven questions at the ladder's
  /// difficulties — the starter pack, before the server's bank downloads.
  notEnoughQuestions,

  /// The server refused or could not be reached.
  unavailable,
}

/// Drives one ladder run.
///
/// The app decides nothing about money. It answers "was this right?" for the
/// level it is on — a choice question's right answer is in the pack — and the
/// moment a level is wrong the run stops and **nothing is sent**. Only a run
/// that reaches the top calls `ladder_top`, and the server re-checks all
/// eleven answers before it pays anything.
class LadderController extends StateNotifier<LadderState?> {
  LadderController(this._ref) : super(null);

  final Ref _ref;

  LadderRemoteDataSource get _remote => _ref.read(ladderRemoteProvider);

  /// Opens a run and picks its eleven questions from the pack.
  ///
  /// It says why it could not start instead of a bare "failed": a phone that
  /// still holds the starter pack has not got eleven questions to climb, and
  /// telling the student to "try again" would send them looking for a network
  /// problem that is not there.
  Future<LadderStart> start() async {
    final session = _ref.read(currentSessionProvider);
    // The school-type view when it is ready, the plain pack otherwise: a
    // student who never opened a subject should still be able to climb.
    final pack = _ref.read(schoolPackProvider).valueOrNull ??
        _ref.read(contentPackProvider).valueOrNull;
    if (session == null || pack == null) return LadderStart.noPack;

    LadderRules? rules;
    try {
      rules = await _remote.start(session.token);
    } catch (_) {
      rules = null;
    }
    if (rules == null || rules.runId.isEmpty) return LadderStart.unavailable;

    final questions = _pick(pack, session.grade, rules);
    if (questions.length < rules.levelCount) return LadderStart.notEnoughQuestions;

    state = LadderState(
      runId: rules.runId,
      questions: questions,
      hintsLeft: rules.hints,
    );
    return LadderStart.started;
  }

  /// One question per level, at the difficulty that level asks for.
  ///
  /// Only choice questions: a written answer is judged by the server, and the
  /// ladder has to know immediately whether the run just ended.
  List<Question> _pick(ContentPack pack, int grade, LadderRules rules) {
    final random = Random();
    final used = <String>{};
    final picked = <Question>[];

    // المادة المقفولة من الإعدادات مابتظهرش في السلم كمان.
    final locked = _ref.read(settingsStoreProvider).lockedSubjects;
    for (final difficulty in rules.difficulties) {
      final pool = pack.questions
          .where((question) =>
              question.grade == grade &&
              question.kind == QuestionKind.choice &&
              question.difficulty == difficulty &&
              !locked.contains(question.subjectId) &&
              !used.contains(question.id))
          .toList();
      if (pool.isEmpty) continue;
      final question = pool[random.nextInt(pool.length)];
      used.add(question.id);
      picked.add(question);
    }
    return picked;
  }

  /// Answers the level on screen. A wrong answer ends the run on the spot.
  Future<void> answer(int option) async {
    final current = state;
    if (current == null || !current.isRunning || current.isAnswered) return;
    final question = current.current;
    if (question == null) return;

    final wasRight = option == question.correctIndex;
    if (!wasRight) {
      state = current.copyWith(selected: option, status: LadderStatus.failed);
      return;
    }

    state = current.copyWith(selected: option);

    // Last level answered right: this is the only moment anything is sent.
    if (current.index + 1 >= current.questions.length) {
      await _top();
    }
  }

  /// «التالي» after a right answer. A wrong one has already stopped the run.
  void next() {
    final current = state;
    if (current == null || !current.isRunning || !current.isAnswered) return;
    state = current.copyWith(index: current.index + 1, clearAnswer: true);
  }

  /// A hint rules out one wrong option. Two for the whole run, free.
  void useHint() {
    final current = state;
    if (current == null || !current.isRunning || current.isAnswered) return;
    if (current.hintsLeft <= 0) return;
    final question = current.current;
    if (question == null || question.options.length < 2) return;
    final wrong = (question.correctIndex + 1) % question.options.length;
    state = current.copyWith(
      hintsLeft: current.hintsLeft - 1,
      eliminated: wrong,
    );
  }

  /// A skip counts as a wrong answer: the run stops and nothing is earned.
  void skip() {
    final current = state;
    if (current == null || !current.isRunning) return;
    state = current.copyWith(status: LadderStatus.failed);
  }

  Future<void> _top() async {
    final current = state;
    final session = _ref.read(currentSessionProvider);
    if (current == null || session == null) return;

    state = current.copyWith(submitting: true);
    final answers = [
      for (final question in current.questions)
        {
          'question_id': question.id,
          'chosen_index': question.correctIndex,
          'hint_used': false,
        }
    ];

    LadderResult? result;
    try {
      result = await _remote.top(
        token: session.token,
        runId: current.runId,
        answers: answers,
      );
    } catch (_) {
      result = null;
    }
    if (!mounted) return;

    final now = state;
    if (now == null) return;

    if (result == null || !result.topped) {
      // The server refused or could not be reached. The run is not paid, and
      // saying so is better than showing a 500 the server never agreed to.
      state = now.copyWith(submitting: false, status: LadderStatus.failed);
      return;
    }

    _ref.invalidate(dailyGoalProvider);
    state = now.copyWith(
      submitting: false,
      status: LadderStatus.topped,
      points: result.points,
      bonus: result.bonus,
    );
  }

  /// Back to the subject list after a run ends.
  void reset() => state = null;
}

/// The ladder's server calls, in one provider so a test can stand in for the
/// network without a server.
final ladderRemoteProvider = Provider<LadderRemoteDataSource>((ref) {
  return LadderRemoteDataSource(ref.watch(typedRpcProvider));
});

final ladderControllerProvider =
    StateNotifierProvider<LadderController, LadderState?>((ref) {
  return LadderController(ref);
});
