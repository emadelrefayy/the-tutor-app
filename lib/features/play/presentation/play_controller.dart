import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../balance/presentation/balance_controller.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../characters/presentation/characters_controller.dart';
import '../../content/domain/content_pack.dart';
import '../../content/domain/curriculum.dart';
import '../../content/presentation/content_pack_controller.dart';
import '../../goal/presentation/daily_goal_controller.dart';
import '../../daily/data/daily_store.dart';
import '../../mistakes/domain/mistake.dart';
import '../../settings/presentation/sound.dart';
import '../../stats/presentation/stats_controller.dart';
import '../domain/attempt_outcome.dart';
import '../domain/play_request.dart';
import '../domain/round_state.dart';

/// Drives one round of practice.
///
/// A round starts only when the student picks a subject: there is no round
/// until they ask for one, so opening the app never shows questions from a
/// subject they did not choose.
///
/// The questions come from the content pack on the device, so a round starts
/// offline. The scoring does not: every answer is sent to `submit_attempt`, and
/// the points, the duplicate rule and the help cost all come back from the
/// server. If the answer cannot be sent, the round says so and grants nothing,
/// because a point this app invented would be a point the server never agreed
/// to.
class PlayController extends StateNotifier<RoundState?> {
  PlayController(this._ref) : super(null);

  final Ref _ref;

  /// How many questions a practice round asks.
  ///
  /// Ten, the number the old game used: a round that ends after five answers
  /// never reaches the hard questions of a subject, so it feels like a sample
  /// rather than a round.
  static const int roundSize = 10;

  PlayRequest? _request;

  /// The subject and term this round belongs to, or null before one is picked.
  PlayRequest? get request => _request;

  /// The pack the round draws from: the same one the picker counted with, so
  /// the number the student saw is the number they play.
  ContentPack? get _pack =>
      _ref.read(schoolPackProvider).valueOrNull ??
      _ref.read(contentPackProvider).valueOrNull;

  /// Starts a round for one subject and term.
  void start(PlayRequest request) {
    _request = request;
    final pack = _pack;
    if (pack == null) {
      // The pack is still loading; the round screen calls [ensureStarted] when
      // it arrives, so the student sees a progress bar, not an empty round.
      state = null;
      return;
    }
    _build(pack, request);
  }

  /// مولّد العشوائية بتاع اختيار أسئلة الجولة.
  final Random _random = Random();

  /// آخر أسئلة فتحت لكل (صف، مادة، ترم) — عشان الجلسة اللي بعدها ما تطلعش
  /// بنفس الأسئلة، مش بس بترتيب مختلف.
  final Map<String, Set<String>> _lastRoundIds = {};

  void _build(ContentPack pack, PlayRequest request) {
    final key = '${request.grade}|${request.subjectId}|${request.term}';
    final questions = pickRound(
      pack.playableFor(
        grade: request.grade,
        term: request.term,
        subjectId: request.subjectId,
      ).toList(),
      roundSize,
      _random,
      avoid: _lastRoundIds[key] ?? const <String>{},
    );
    _lastRoundIds[key] = questions.map((question) => question.id).toSet();
    state = RoundState(questions: questions, term: request.term);
  }

  /// Called by the round screen when the pack arrives after the pick.
  void ensureStarted(ContentPack pack) {
    final request = _request;
    if (request == null || state != null) return;
    _build(pack, request);
  }

  /// The terms this subject actually has questions for, in order. A term with
  /// nothing in it is not offered: opening it would show an empty round.
  List<int> termsForRequest() {
    final request = _request;
    final pack = _pack;
    if (request == null || pack == null) return const [];
    return pack.termsFor(request.grade, subjectId: request.subjectId);
  }

  /// Switches the round to another term of the same subject and starts again.
  void switchTerm(int term) {
    final request = _request;
    final pack = _pack;
    if (request == null || pack == null) return;
    _request = request.copyWith(term: term);
    _build(pack, _request!);
  }

  /// What the second hint costs, in points. The same number the server reads
  /// from its settings.
  static const int hintCost = 5;

  /// Opens the next hint on the question.
  ///
  /// Two per question, exactly like the old game: the first is free and points
  /// at the lesson, the second costs [hintCost] and gives the explanation. The
  /// app does not take the points itself; it sends the count and the server
  /// applies the price. The second hint is not offered when the purse has less
  /// than it costs, which is also the old rule.
  void useHint() {
    final current = state;
    if (current == null || current.isAnswered || current.isFinished) return;
    if (current.hintsExhausted) return;
    final question = current.current;
    if (question == null) return;

    final paid = current.hints.length == 1;
    if (paid) {
      final balance = _ref.read(balanceControllerProvider)?.balance;
      if (balance != null && balance < hintCost) return;
    }

    state = current.copyWith(
      hints: [
        ...current.hints,
        paid ? _paidHint(question) : _freeHint(question)
      ],
      hintsPaid: current.hintsPaid + (paid ? 1 : 0),
    );
  }

  /// The free hint: the lesson the question came from, which is what the old
  /// game showed for its first hint. It never spells out the answer.
  String _freeHint(Question question) {
    final lesson = question.lesson.trim();
    if (lesson.isNotEmpty) {
      // اسم الدرس بييجي جاهز بحكايته في البنك، فمابنحطش «الدرس:» مرتين.
      return lesson.startsWith('الدرس') ? lesson : 'الدرس: $lesson';
    }
    if (question.kind == QuestionKind.written) {
      return 'الإجابة كلمة واحدة موجودة في الدرس.';
    }
    return 'استبعد الاختيارات اللي مش منطقية، وواحد هيفضل.';
  }

  /// The paid hint: the explanation that came with the question.
  String _paidHint(Question question) {
    if (question.explanation.isNotEmpty) return question.explanation;
    final lesson = question.lesson.trim();
    if (lesson.isNotEmpty) {
      return lesson.startsWith('الدرس') ? lesson : 'الدرس: $lesson';
    }
    return 'مفيش تلميح زيادة للسؤال ده.';
  }

  /// The student passes on a question.
  ///
  /// Nothing is sent: a skip earns no points, so there is nothing for the
  /// server to score. The streak stays where it was, which is what the old game
  /// did too, and the round moves on.
  void skip() {
    final current = state;
    if (current == null || current.isAnswered || current.isFinished) return;
    state = current.copyWith(
      index: current.index + 1,
      skipped: current.skipped + 1,
      clearAnswer: true,
    );
  }

  /// "شيل اتنين": takes away two wrong options on a choice question.
  ///
  /// Free, once per question, and only on choice questions. The old game did
  /// exactly this: it picked two of the wrong options at random. The answer is
  /// still the server's to judge, so this changes what is on screen, never the
  /// score.
  void useFifty() {
    final current = state;
    if (current == null || current.isAnswered || current.isFinished) return;
    if (current.fiftyUsed) return;
    final question = current.current;
    if (question == null || question.kind != QuestionKind.choice) return;

    final wrong = <int>[
      for (var i = 0; i < question.options.length; i++)
        if (i != question.correctIndex) i,
    ];
    if (wrong.length < 2) return;
    wrong.shuffle();
    state = current.copyWith(
      fiftyUsed: true,
      fiftyHidden: wrong.take(2).toList(),
    );
  }

  void answer(int option) {
    final current = state;
    if (current == null || current.isAnswered || current.isFinished) return;
    final question = current.current;
    if (question == null || current.fiftyHidden.contains(option)) return;

    final wasRight = question.acceptsOption(option);
    state = current.copyWith(
      selected: option,
      correct: wasRight ? current.correct + 1 : current.correct,
      answered: current.answered + 1,
      submitting: true,
    );
    _submit(question, option, current.hints.length);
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

    state = current.copyWith(
      writtenAnswer: typed,
      answered: current.answered + 1,
      submitting: true,
    );
    _submit(question, null, current.hints.length, writtenAnswer: typed);
  }

  Future<void> _submit(Question question, int? option, int hintsUsed,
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
            hintsUsed: hintsUsed,
          );
    } catch (_) {
      outcome = const AttemptOutcome.unsaved();
    }

    if (!mounted) return;
    // نغمة على الإجابة، زي القديمة، وبتتحكم من الإعدادات.
    playAnswerTone(
      soundOn: _ref.read(settingsStoreProvider).soundOn,
      correct: outcome.correct,
    );
    // The answer was scored, so today's points changed: ask the server for the
    // new figure instead of adding it up on the phone.
    _ref.invalidate(dailyGoalProvider);
    // الجنيهات اللي السيرفر منحها بتتضاف للحصالة. قبل كده كنا بنطلب رقم
    // السيرفر بس، والسيرفر مش بيحسب الحصالة من الإجابات (الحصالة بتتكتب من
    // الجهاز)، فالحصالة كانت بتفضل صفر للأبد (باج، ٢٦ ديسمبر ٢٠٢٦).
    final purse = _ref.read(balanceControllerProvider.notifier);
    if (outcome.points > 0) {
      unawaited(purse.applyDelta(outcome.points));
    } else {
      unawaited(purse.syncNow());
    }
    final now = state;
    // The student may have moved on while the answer was in flight. Then the
    // outcome belongs to a question that is no longer on screen, and the total
    // still has to count it.
    if (now == null) return;
    if (now.current?.id != question.id) {
      state = now.copyWith(earned: now.earned + outcome.points);
      return;
    }
    // The streak counts only answers the server actually took: a duplicate is
    // not a fresh right answer, and an unsaved one is not known at all.
    final counted = outcome.saved && !outcome.duplicate;
    final streak =
        !counted ? now.streak : (outcome.correct ? now.streak + 1 : 0);
    // إجابة غلط بتتخزن على الموبايل لـ«راجع أخطائي». دي مساعدة مذاكرة،
    // مش نقاط: مابتلمسش أي حساب على السيرفر.
    if (outcome.saved && !outcome.correct) {
      unawaited(_ref.read(mistakeStoreProvider).add(Mistake(
            questionId: question.id,
            subjectId: question.subjectId,
            grade: question.grade,
            times: 1,
            lastWrongAt: DateTime.now(),
          )));
    }
    state = now.copyWith(
      submitting: false,
      outcome: outcome,
      missed: outcome.saved && !outcome.correct
          ? [...now.missed, question.id]
          : now.missed,
      streak: streak,
      bestStreak: streak > now.bestStreak ? streak : now.bestStreak,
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
    // آخر سؤال: تحدي اليوم بيتسجل (أفضل نتيجة وعدد اللعب)، والحصالة اللي
    // وصلها الطالب بتتسجل كأفضل حصالة على الجهاز.
    if (state!.isFinished && state!.mode == RoundMode.daily) {
      unawaited(_ref
          .read(dailyStoreProvider)
          .played(dayKeyFor(DateTime.now()), state!.earned));
    }
    if (state!.isFinished) {
      final finished = state!;
      final purse = _ref.read(balanceControllerProvider)?.balance;
      if (purse != null) {
        unawaited(_ref.read(purseHistoryProvider).note(purse));
        // نفس أرقام اللعبة القديمة: عدد الجولات، اللي اتجاوب، الصح، وآخر حصالة.
        unawaited(_ref.read(statsControllerProvider.notifier).afterRound(
              answered: finished.answered,
              correct: finished.correct,
              purse: purse,
            ));
      }
    }
  }

  /// «ديمو الصور»: جولة قصيرة من الأسئلة اللي فيها رسم، لحد أربعة.
  ///
  /// The old game had a four-question demo whose point was to prove a drawing
  /// shows above the text. It is offered only when the bank actually has such
  /// questions, so the button never opens an empty round.
  bool hasImageQuestions() {
    final pack = _pack;
    if (pack == null) return false;
    return pack.questions.any((q) => (q.imagePath ?? '').isNotEmpty);
  }

  bool startImageDemo() {
    final pack = _pack;
    if (pack == null) return false;
    final questions = pack.questions
        .where((q) => (q.imagePath ?? '').isNotEmpty)
        .take(4)
        .toList();
    if (questions.isEmpty) return false;
    _request = null;
    state = RoundState(
      questions: questions,
      term: questions.first.term,
      mode: RoundMode.quick,
    );
    return true;
  }

  /// Starts today's challenge: one question from every subject the grade
  /// studies, which is what the old game's «تحدي اليوم» asked.
  ///
  /// The questions come from the pack on the device, so the challenge opens
  /// offline; the scoring is still the server's, one answer at a time.
  bool startDaily() {
    final pack = _pack;
    final session = _ref.read(currentSessionProvider);
    if (pack == null || session == null) return false;

    final locked = _ref.read(settingsStoreProvider).lockedSubjects;
    // مواد التحدي: اللي في الباكدج، ولو الباكدج مش شايل قائمة مواد بناخد
    // مواد الصف من المنهج — عشان الزرار ما يبقاش ميت من غير ما الطالب يعرف.
    final subjectIds = pack.subjects.isNotEmpty
        ? pack.subjects.map((subject) => subject.id).toList()
        : (curriculumSubjects[session.grade] ?? const <String>[]);
    // المادة المقفولة من الإعدادات مابتظهرش، والمادة اللي مالهاش أسئلة في
    // الصف ده بتتخطى (مش بتوقّع الشاشة).
    final questions =
        pack.dailyPick(session.grade, subjectIds, locked: locked);
    if (questions.isEmpty) return false;
    _request = null;
    state = RoundState(
      questions: questions,
      term: questions.first.term,
      mode: RoundMode.daily,
    );
    return true;
  }

  /// Starts a round from the wrong answers kept on this phone, up to ten of
  /// them, the way the old game's "اختبر نفسك" worked. Questions the current
  /// pack no longer has are skipped, so an old pack cannot break the round.
  bool reviewMistakes() {
    final pack = _pack;
    if (pack == null) return false;
    final ids = _ref.read(mistakeStoreProvider).read().map((m) => m.questionId);
    final byId = {for (final q in pack.questions) q.id: q};
    final questions = [
      for (final id in ids)
        if (byId[id] != null) byId[id]!,
    ].take(roundSize).toList();
    if (questions.isEmpty) return false;
    _request = null;
    state = RoundState(
      questions: questions,
      term: questions.first.term,
      mode: RoundMode.mistakes,
    );
    return true;
  }

  /// Plays the same subject and term again from the first question.
  void restart() {
    final request = _request;
    final pack = _pack;
    if (request != null && pack != null) {
      _build(pack, request);
      return;
    }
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
  // شخصية المادة اللي بتتلعب: سليم لعربي، روما لإنجليزي، موكا لرياضيات،
  // يحيى لدراسات. الأول في القايمة مش شخصية أي مادة.
  final subjectId = ref.read(playControllerProvider.notifier).request?.subjectId;
  if (subjectId != null) {
    for (final character in characters) {
      if (character.subject == subjectId) return character;
    }
  }
  return characters.first;
});


/// أسئلة الجولة: بنخلط البنك الأول وبعدين ناخد [size].
///
/// قبل كده كنا بناخد أول [size] سؤال في ترتيب الباكدج من غير خلط، فكل جلسة
/// كانت بتفتح بنفس الأسئلة بالظبط (شكوى عماد، ٢٦ ديسمبر ٢٠٢٦). والخلط كمان
/// بيقلل إن الطالب يجاوب نفس السؤال مرتين في يوم، والسيرفر بيرفض التكرار
/// ويدّي صفر نقطة.
List<Question> pickRound(
  List<Question> pool,
  int size,
  Random random, {
  Set<String> avoid = const <String>{},
}) {
  // أسئلة الجلسة اللي فاتت بنستبعدها لو فيه بدايل كفاية. لو البنك صغير
  // (أقل من ضعف حجم الجولة) بنرجع للبنك كله بدل ما نطلع جولة ناقصة.
  final fresh = pool.where((q) => !avoid.contains(q.id)).toList();
  final source = fresh.length >= size ? fresh : pool;
  final shuffled = List<Question>.of(source)..shuffle(random);
  return shuffled.take(size).toList();
}
