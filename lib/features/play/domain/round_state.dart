import '../../characters/domain/character.dart';
import '../../content/domain/content_pack.dart';
import 'attempt_outcome.dart';

/// Which kind of round this is. The header says it out loud, the way the old
/// game did ("جولة سريعة" / "تحدي اليوم" / "السلم · المستوى ٣ من ١١").
enum RoundMode { quick, daily, mistakes }

/// One practice round: the questions, where the student is, and how they did.
class RoundState {
  const RoundState({
    required this.questions,
    this.term = 1,
    this.index = 0,
    this.selected,
    this.writtenAnswer,
    this.correct = 0,
    this.earned = 0,
    this.outcome,
    this.submitting = false,
    this.hints = const [],
    this.hintsPaid = 0,
    this.fiftyUsed = false,
    this.fiftyHidden = const [],
    this.mode = RoundMode.quick,
    this.skipped = 0,
    this.streak = 0,
    this.bestStreak = 0,
    this.missed = const [],
    this.answered = 0,
  });

  final List<Question> questions;

  /// The term this round draws from. One pack holds both terms, so a round
  /// says which one it is playing rather than mixing them.
  final int term;
  final int index;

  /// The option the student tapped for the current question, or null while the
  /// question is still open.
  final int? selected;

  /// What the student typed for a written question, or null. The server decides
  /// whether it counts as right; the app only remembers what was typed.
  final String? writtenAnswer;
  final int correct;

  /// Points the server has granted in this round so far.
  final int earned;

  /// What the server said about the answer on screen, or null while it is still
  /// deciding.
  final AttemptOutcome? outcome;

  /// An answer is on its way to the server.
  final bool submitting;

  /// The hints opened on this question, in order: at most two, the first free
  /// and the second paid, the way the old game had them.
  final List<String> hints;

  /// How many of [hints] were paid. The server applies the cost from the count
  /// it is sent, so this is only what the screen shows.
  final int hintsPaid;

  /// A hint is open on this question.
  bool get hintUsed => hints.isNotEmpty;

  /// No more hints left on this question.
  bool get hintsExhausted => hints.length >= 2;

  /// "شيل اتنين" was used on this question. Once per question, free, and only
  /// on a choice question, exactly as the old game had it.
  final bool fiftyUsed;

  /// The options "شيل اتنين" took away.
  final List<int> fiftyHidden;

  /// Which kind of round this is, so the header can name it.
  final RoundMode mode;

  /// Questions the student passed on. A skip sends nothing and earns nothing.
  final int skipped;

  /// Right answers in a row right now, and the best run this round. The old
  /// game kept both and used the streak to pick the character's mood.
  final int streak;
  final int bestStreak;

  /// How many questions were actually answered. A question the student walked
  /// past is neither right nor wrong, so accuracy counts this, not the total.
  final int answered;

  /// The questions the server marked wrong in this round, in order. The end
  /// card lists them and the phone keeps them for "راجع أخطائي".
  final List<String> missed;

  bool get isAnswered => selected != null || writtenAnswer != null;

  bool get isFinished => questions.isNotEmpty && index >= questions.length;

  Question? get current => index < questions.length ? questions[index] : null;

  bool get lastWasCorrect {
    final question = current;
    if (question == null || !isAnswered) return false;
    // A written answer has no option to compare, so only the server can say.
    if (question.kind == QuestionKind.written) return outcome?.correct ?? false;
    return selected != null && question.acceptsOption(selected!);
  }

  RoundState copyWith({
    int? term,
    int? index,
    int? selected,
    String? writtenAnswer,
    int? correct,
    int? earned,
    AttemptOutcome? outcome,
    bool? submitting,
    List<String>? hints,
    int? hintsPaid,
    bool? fiftyUsed,
    List<int>? fiftyHidden,
    RoundMode? mode,
    int? skipped,
    int? streak,
    int? bestStreak,
    List<String>? missed,
    int? answered,
    bool clearAnswer = false,
  }) =>
      RoundState(
        questions: questions,
        term: term ?? this.term,
        index: index ?? this.index,
        selected: clearAnswer ? null : (selected ?? this.selected),
        writtenAnswer:
            clearAnswer ? null : (writtenAnswer ?? this.writtenAnswer),
        correct: correct ?? this.correct,
        earned: earned ?? this.earned,
        outcome: clearAnswer ? null : (outcome ?? this.outcome),
        submitting: submitting ?? this.submitting,
        hints: clearAnswer ? const [] : (hints ?? this.hints),
        hintsPaid: clearAnswer ? 0 : (hintsPaid ?? this.hintsPaid),
        fiftyUsed: clearAnswer ? false : (fiftyUsed ?? this.fiftyUsed),
        fiftyHidden: clearAnswer ? const [] : (fiftyHidden ?? this.fiftyHidden),
        mode: mode ?? this.mode,
        skipped: skipped ?? this.skipped,
        streak: streak ?? this.streak,
        bestStreak: bestStreak ?? this.bestStreak,
        missed: missed ?? this.missed,
        answered: answered ?? this.answered,
      );
}

/// How a finished round reads on the certificate.
///
/// The tiers are the old game's own: a clean round, then 70%, then 40%, and the
/// stars at 85/60/30. Accuracy counts answered questions only, so a skipped
/// question is neither right nor wrong.
class RoundVerdict {
  const RoundVerdict({
    required this.accuracy,
    required this.correct,
    required this.wrong,
    required this.title,
    required this.sub,
    required this.stars,
  });

  final int accuracy;
  final int correct;
  final int wrong;
  final String title;
  final String sub;

  /// 0 to 3.
  final int stars;
}

RoundVerdict verdictFor({
  required int correct,
  required int answered,
  required int total,
}) {
  final counted = answered.clamp(0, total);
  final wrong = (counted - correct).clamp(0, counted);
  final accuracy = counted == 0 ? 0 : (correct / counted * 100).round();
  final perfect = counted == total && total > 0 && wrong == 0;

  final String title;
  final String sub;
  if (perfect) {
    title = 'ممتاز! جولة كاملة بدون خطأ';
    sub = 'جولة نضيفة، كل سؤال صح بنقاطه الكاملة';
  } else if (accuracy >= 70) {
    title = 'أحسنت!';
    sub = 'نتيجة حلوة، كمّل كده';
  } else if (accuracy >= 40) {
    title = 'عمل جيد';
    sub = 'راجع الأخطاء وهتتحسن بسرعة';
  } else {
    title = 'لا بأس، حاول تاني';
    sub = 'كل محاولة بتعلمك حاجة جديدة';
  }

  final stars = accuracy >= 85
      ? 3
      : accuracy >= 60
          ? 2
          : accuracy >= 30
              ? 1
              : 0;

  return RoundVerdict(
    accuracy: accuracy,
    correct: correct,
    wrong: wrong,
    title: title,
    sub: sub,
    stars: stars,
  );
}

/// Which face the character shows for the moment the student is in.
///
/// Answering, right, wrong, and the end of the round: the four moments Emad
/// asked for, mapped onto the five states every character already has.
CharacterMood moodForRound(RoundState round) {
  if (round.isFinished) return CharacterMood.celebrating;
  if (!round.isAnswered) return CharacterMood.thinking;
  return round.lastWasCorrect ? CharacterMood.happy : CharacterMood.sad;
}

/// The one line the round shows under an answer, in the student's words.
///
/// It reads only what the server sent back, so a duplicate, a capped answer and
/// a help cost are all explained by the same rule the server applied.
String attemptMessage(AttemptOutcome outcome) {
  if (!outcome.saved) {
    return 'الإجابة ما وصلتش للسيرفر، فمافيش نقاط محسوبة. جرّب تاني لما النت يرجع.';
  }
  if (outcome.duplicate) {
    return 'السؤال ده اتجاوب النهاردة قبل كده، فالنتيجة الأولى هي اللي محسوبة.';
  }
  if (outcome.capped) {
    return 'وصلت لحد الأسئلة المحسوبة النهاردة، فالإجابة اتسجلت من غير نقاط.';
  }
  if (outcome.points > 0) {
    return 'السيرفر حسبلك +${outcome.points} نقطة.';
  }
  if (outcome.correct) {
    return 'إجابة صح، بس مافيش نقاط (المساعدة بتخصم من نقاط السؤال).';
  }
  return 'إجابة غلط، مافيش نقاط.';
}
