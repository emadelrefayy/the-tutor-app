import '../../content/domain/content_pack.dart';

/// Where a ladder run stands.
enum LadderStatus {
  /// Climbing.
  running,

  /// Reached the top: the points and the 500 are the server's.
  topped,

  /// Stopped by a wrong answer or a skip. Nothing is earned, nothing is sent.
  failed,
}

/// One ladder run: eleven levels, two hints, and one mistake ends it.
///
/// The rules are the old game's, word for word: difficulty climbs 3 easy,
/// 5 medium, 3 hard; a single wrong answer (or a skip) stops the run; two hints
/// for the whole run; and 500 for reaching the top.
class LadderState {
  const LadderState({
    required this.runId,
    required this.questions,
    this.index = 0,
    this.hintsLeft = 2,
    this.selected,
    this.eliminated,
    this.status = LadderStatus.running,
    this.points = 0,
    this.bonus = 0,
    this.submitting = false,
  });

  final String runId;
  final List<Question> questions;
  final int index;

  /// Hints left in the whole run, not per question.
  final int hintsLeft;
  final int? selected;
  final int? eliminated;
  final LadderStatus status;

  /// Points the server granted at the top, and the bonus beside them.
  final int points;
  final int bonus;
  final bool submitting;

  bool get isRunning => status == LadderStatus.running;
  bool get isAnswered => selected != null;
  Question? get current => index < questions.length ? questions[index] : null;
  int get level => index + 1;
  int get total => questions.length;

  LadderState copyWith({
    int? index,
    int? hintsLeft,
    int? selected,
    int? eliminated,
    LadderStatus? status,
    int? points,
    int? bonus,
    bool? submitting,
    bool clearAnswer = false,
  }) =>
      LadderState(
        runId: runId,
        questions: questions,
        index: index ?? this.index,
        hintsLeft: hintsLeft ?? this.hintsLeft,
        selected: clearAnswer ? null : (selected ?? this.selected),
        eliminated: clearAnswer ? null : (eliminated ?? this.eliminated),
        status: status ?? this.status,
        points: points ?? this.points,
        bonus: bonus ?? this.bonus,
        submitting: submitting ?? this.submitting,
      );
}
