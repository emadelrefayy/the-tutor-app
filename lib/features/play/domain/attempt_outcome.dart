/// What the server decided about one answer.
///
/// The app never computes this. It sends which option was chosen, and the
/// server looks the question up, decides right or wrong, applies the difficulty
/// points and the help cost, and writes the row. [points] is what it answered.
class AttemptOutcome {
  const AttemptOutcome({
    required this.saved,
    required this.correct,
    required this.points,
    required this.duplicate,
    required this.capped,
  });

  /// The answer never reached the server. Nothing was scored.
  const AttemptOutcome.unsaved()
      : saved = false,
        correct = false,
        points = 0,
        duplicate = false,
        capped = false;

  final bool saved;
  final bool correct;
  final int points;

  /// This question was already answered today, so this answer scored nothing
  /// and the first result stands.
  final bool duplicate;

  /// The daily scored limit was reached, so the answer was recorded and scored
  /// zero.
  final bool capped;

  factory AttemptOutcome.fromJson(Map<String, dynamic> json) => AttemptOutcome(
        saved: true,
        correct: json['correct'] as bool? ?? false,
        points: (json['points'] as num?)?.toInt() ?? 0,
        duplicate: json['duplicate'] as bool? ?? false,
        capped: json['capped'] as bool? ?? false,
      );
}

/// Where the round sends an answer. One method, so a test can stand in for the
/// network without touching the server.
abstract class AttemptSubmitter {
  /// One door for both kinds of answer: a choice sends the option it picked, a
  /// written question sends the text. Exactly one of [chosenIndex] and
  /// [writtenAnswer] is set.
  Future<AttemptOutcome> submit({
    required String token,
    required String questionId,
    required int hintsUsed,
    int? chosenIndex,
    String? writtenAnswer,
  });
}
