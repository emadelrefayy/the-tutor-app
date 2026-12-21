/// The round totals the old game kept on the phone.
///
/// `last` is the purse at the end of the last round, `best` the highest purse
/// ever, and the counters add up every round the student finished. They are a
/// memory on the device — the points themselves are the server's — which is
/// exactly how the old game's `stats` worked.
class StudentStats {
  const StudentStats({
    this.rounds = 0,
    this.answered = 0,
    this.correct = 0,
    this.last = 0,
    this.best = 0,
  });

  final int rounds;
  final int answered;
  final int correct;
  final int last;
  final int best;

  int get accuracy => answered == 0 ? 0 : (correct / answered * 100).round();

  /// One finished round: it counts, and the purse it ended with is the last
  /// one and maybe the best one.
  StudentStats afterRound(
          {required int answeredNow,
          required int correctNow,
          required int purse}) =>
      StudentStats(
        rounds: rounds + 1,
        answered: answered + answeredNow,
        correct: correct + correctNow,
        last: purse,
        best: purse > best ? purse : best,
      );

  Map<String, dynamic> toJson() => {
        'rounds': rounds,
        'answered': answered,
        'correct': correct,
        'last': last,
        'best': best,
      };

  factory StudentStats.fromJson(Map<String, dynamic> json) => StudentStats(
        rounds: (json['rounds'] as num?)?.toInt() ?? 0,
        answered: (json['answered'] as num?)?.toInt() ?? 0,
        correct: (json['correct'] as num?)?.toInt() ?? 0,
        last: (json['last'] as num?)?.toInt() ?? 0,
        best: (json['best'] as num?)?.toInt() ?? 0,
      );
}
