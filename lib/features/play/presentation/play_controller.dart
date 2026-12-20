import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../characters/presentation/characters_controller.dart';
import '../../content/domain/content_pack.dart';
import '../../content/presentation/content_pack_controller.dart';
import '../domain/attempt_outcome.dart';
import '../domain/round_state.dart';

/// Drives one round of practice.
///
/// The questions come from the content pack on the device, so a round starts
/// offline. The scoring does not: every answer is sent to `submit_attempt`, and
/// the points, the duplicate rule and the help cost all come back from the
/// server. If the answer cannot be sent, the round says so and grants nothing,
/// because a point this app invented would be a point the server never agreed
/// to.
class PlayController extends StateNotifier<RoundState?> {
  PlayController(this._ref) : super(null) {
    _start();
  }

  final Ref _ref;

  /// How many questions a practice round asks.
  static const int roundSize = 5;

  void _start() {
    final session = _ref.read(currentSessionProvider);
    if (session == null) return;
    final pack = _ref.read(contentPackProvider).valueOrNull;
    if (pack == null) return;
    _build(pack, session.grade);
  }

  void _build(ContentPack pack, int grade, {int? term}) {
    // One term per round, never a mix of the two: the pack holds both, and the
    // round opens on the term that has content for this grade.
    final chosen = term ?? pack.defaultTermFor(grade) ?? 1;
    final questions =
        pack.playableFor(grade: grade, term: chosen).take(roundSize).toList();
    state = RoundState(questions: questions, term: chosen);
  }

  /// The terms this grade can actually play, in order.
  List<int> termsForGrade() {
    final session = _ref.read(currentSessionProvider);
    final pack = _ref.read(contentPackProvider).valueOrNull;
    if (session == null || pack == null) return const [];
    return pack.termsFor(session.grade);
  }

  /// Switches the round to another term and starts it again.
  void switchTerm(int term) {
    final session = _ref.read(currentSessionProvider);
    final pack = _ref.read(contentPackProvider).valueOrNull;
    if (session == null || pack == null) return;
    _build(pack, session.grade, term: term);
  }

  /// Called when the pack arrives, so a round can start on a cold open.
  void startWithPack(ContentPack pack) {
    final session = _ref.read(currentSessionProvider);
    if (session == null || state != null) return;
    _build(pack, session.grade);
  }

  /// The help rules out one wrong option. What it costs is the server's
  /// decision, applied when the answer is scored.
  void useHint() {
    final current = state;
    if (current == null || current.isAnswered || current.isFinished) return;
    if (current.hintUsed) return;
    final question = current.current;
    if (question == null || question.options.length < 2) return;
    final wrong = (question.correctIndex + 1) % question.options.length;
    state = current.copyWith(hintUsed: true, eliminated: wrong);
  }

  void answer(int option) {
    final current = state;
    if (current == null || current.isAnswered || current.isFinished) return;
    final question = current.current;
    if (question == null || option == current.eliminated) return;

    final wasRight = option == question.correctIndex;
    state = current.copyWith(
      selected: option,
      correct: wasRight ? current.correct + 1 : current.correct,
      submitting: true,
    );
    _submit(question, option, current.hintUsed);
  }

  /// A written question: the student types the answer and the server judges it.
  /// Nothing here decides whether it is right, so a wrong answer cannot look
  /// right on the phone while the server says otherwise.
  void answerWritten(String text) {
    final current = state;
    if (current == null || current.isAnswered || current.isFinished) return;
    final question = current.current;
    if (question == null || question.kind != QuestionKind.written) return;
    final typed = text.trim();
    if (typed.isEmpty) return;

    state = current.copyWith(writtenAnswer: typed, submitting: true);
    _submit(question, null, current.hintUsed, writtenAnswer: typed);
  }

  Future<void> _submit(Question question, int? option, bool hintUsed,
      {String? writtenAnswer}) async {
    final session = _ref.read(currentSessionProvider);
    if (session == null) {
      state = state?.copyWith(submitting: false);
      return;
    }

    AttemptOutcome outcome;
    try {
      outcome = await _ref.read(attemptSubmitterProvider).submit(
            token: session.token,
            questionId: question.id,
            chosenIndex: option,
            writtenAnswer: writtenAnswer,
            hintUsed: hintUsed,
          );
    } catch (_) {
      outcome = const AttemptOutcome.unsaved();
    }

    if (!mounted) return;
    final now = state;
    // The student may have moved on while the answer was in flight. Then the
    // outcome belongs to a question that is no longer on screen, and the total
    // still has to count it.
    if (now == null) return;
    if (now.current?.id != question.id) {
      state = now.copyWith(earned: now.earned + outcome.points);
      return;
    }
    state = now.copyWith(
      submitting: false,
      outcome: outcome,
      earned: now.earned + outcome.points,
      // A written answer is counted right only because the server said so.
      correct: question.kind == QuestionKind.written && outcome.correct
          ? now.correct + 1
          : now.correct,
    );
  }

  void next() {
    final current = state;
    if (current == null) return;
    state = current.copyWith(index: current.index + 1, clearAnswer: true);
  }

  void restart() {
    final current = state;
    if (current == null) return;
    state = RoundState(questions: current.questions);
  }
}

final playControllerProvider =
    StateNotifierProvider<PlayController, RoundState?>((ref) {
  return PlayController(ref);
});

/// The character a round shows. One character for now; the picker comes with
/// the profile work.
final roundCharacterProvider = FutureProvider.autoDispose((ref) async {
  final characters = await ref.watch(charactersProvider.future);
  if (characters.isEmpty) return null;
  return characters.first;
});
