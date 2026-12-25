/// نماذج السيشن: الشكل اللي بيرجع من دوال السيرفر.
///
/// كل حاجة هنا بتيجي من RPC في `v2`، والتطبيق مش بيقرا جداول.
/// الاختبارات بتستخدم نفس الشكل اللي رجع من الدوال الحقيقية.
library;

/// معلومات السيشن وقت الإنشاء أو الانضمام.
/// نتيجة محاولة الانضمام: إما سيشن، أو سبب رفض مفهوم للطالب.
class SessionJoinOutcome {
  const SessionJoinOutcome.info(this.info)
      : error = null,
        sessionGrade = null,
        studentGrade = null;
  const SessionJoinOutcome.error(
    this.error, {
    this.sessionGrade,
    this.studentGrade,
  }) : info = null;

  final SessionInfo? info;

  /// كود الخطأ من السيرفر: not_found / wrong_grade / already_started /
  /// ended / full.
  final String? error;
  final int? sessionGrade;
  final int? studentGrade;
}

class SessionInfo {
  const SessionInfo({
    required this.code,
    required this.sessionId,
    required this.questionCount,
    required this.durationSeconds,
    required this.status,
  });

  final String code;
  final String sessionId;
  final int questionCount;
  final int durationSeconds;
  final String status;

  factory SessionInfo.fromJson(Map<String, dynamic> json) {
    return SessionInfo(
      code: (json['code'] as String?) ?? '',
      sessionId: (json['session_id'] as String?) ?? '',
      questionCount: (json['question_count'] as num?)?.toInt() ?? 0,
      durationSeconds: (json['duration_seconds'] as num?)?.toInt() ?? 0,
      status: (json['status'] as String?) ?? 'lobby',
    );
  }

  /// لما السيرفر يرفض (كود غلط، سيشن بدأت، الغرفة مليانة).
  static String? errorOf(Object? data) {
    if (data is Map && data['error'] is String) return data['error'] as String;
    return null;
  }
}

/// لاعب في غرفة الانتظار.
class SessionPlayer {
  const SessionPlayer({required this.name});

  final String name;

  factory SessionPlayer.fromJson(Map<String, dynamic> json) {
    return SessionPlayer(name: (json['name'] as String?) ?? '');
  }
}

/// غرفة الانتظار: الحالة والأسماء.
class SessionLobby {
  const SessionLobby({
    required this.code,
    required this.status,
    required this.isHost,
    required this.players,
    required this.questionCount,
    required this.durationSeconds,
    this.countdownSeconds = 0,
  });

  final String code;
  final String status;
  final bool isHost;

  /// الباقي من عدّاد البداية (٣ ثواني) لو السيشن بدأت.
  final int countdownSeconds;
  final List<SessionPlayer> players;
  final int questionCount;
  final int durationSeconds;

  factory SessionLobby.fromJson(Map<String, dynamic> json) {
    final players = (json['players'] as List?) ?? const [];
    return SessionLobby(
      code: (json['code'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'lobby',
      isHost: json['is_host'] == true,
      players: players
          .whereType<Map>()
          .map((p) => SessionPlayer.fromJson(Map<String, dynamic>.from(p)))
          .toList(),
      questionCount: (json['question_count'] as num?)?.toInt() ?? 0,
      durationSeconds: (json['duration_seconds'] as num?)?.toInt() ?? 0,
      countdownSeconds: (json['countdown_seconds'] as num?)?.toInt() ?? 0,
    );
  }
}

/// سؤال في السيشن. مفيش `correct_index` هنا عن قصد: الإجابة الصح على السيرفر بس.
class SessionQuestion {
  const SessionQuestion({
    required this.position,
    required this.id,
    required this.prompt,
    required this.options,
    required this.kind,
  });

  final int position;
  final String id;
  final String prompt;
  final List<String> options;
  final String kind;

  factory SessionQuestion.fromJson(Map<String, dynamic> json) {
    final options = (json['options'] as List?) ?? const [];
    return SessionQuestion(
      position: (json['position'] as num?)?.toInt() ?? 0,
      id: (json['id'] as String?) ?? '',
      prompt: (json['prompt'] as String?) ?? '',
      options: options.map((o) => o.toString()).toList(),
      kind: (json['kind'] as String?) ?? 'choice',
    );
  }
}

/// إجابة سجّلها اللاعب.
class SessionAnswer {
  const SessionAnswer({
    required this.position,
    required this.chosen,
    required this.correct,
    this.points = 0,
  });

  final int position;
  final int? chosen;
  final bool correct;

  /// نقاط الإجابة دي: ١٠ لو صح + لحد ٥ على السرعة، وصفر لو غلط.
  final int points;

  factory SessionAnswer.fromJson(Map<String, dynamic> json) {
    return SessionAnswer(
      position: (json['position'] as num?)?.toInt() ?? 0,
      chosen: (json['chosen'] as num?)?.toInt(),
      correct: json['correct'] == true,
      points: (json['points'] as num?)?.toInt() ?? 0,
    );
  }
}

/// حالة السيشن للاعب: الوقت الباقي والأسئلة وإجاباته.
class SessionState {
  const SessionState({
    required this.status,
    required this.secondsLeft,
    required this.questions,
    required this.answers,
    required this.myScore,
    required this.myCorrect,
    required this.isHost,
    this.currentPosition = 0,
    this.secondsLeftInQuestion = 0,
    this.perQuestionSeconds = 0,
    this.countdownSeconds = 0,
    this.questionCount = 0,
  });

  final String status;
  final int secondsLeft;
  final List<SessionQuestion> questions;
  final List<SessionAnswer> answers;
  final int myScore;
  final int myCorrect;
  final bool isHost;

  /// رقم السؤال اللي الكل واقف عليه دلوقتي: ٠ وقت العدّاد، وبعد كده
  /// ١..عدد الأسئلة. الرقم ده من السيرفر، فكل الطلبة شايفين نفس السؤال.
  final int currentPosition;

  /// الباقي من نافذة السؤال الحالي بالثواني.
  final int secondsLeftInQuestion;

  /// مدة السؤال الواحد.
  final int perQuestionSeconds;

  /// الباقي من عدّاد البداية (٣-٢-١).
  final int countdownSeconds;

  /// عدد أسئلة السيشن زي ما السيرفر قاله (مش طول القايمة، عشان يبقى
  /// الرقم صح حتى لو سؤال اتشال).
  final int questionCount;

  /// العدد اللي بيتعرض للطالب: من السيرفر، ولو مش موجود نحسبه من القايمة.
  int get totalQuestions =>
      questionCount > 0 ? questionCount : questions.length;

  bool get isRunning => status == 'running';
  bool get isFinished => status == 'finished';

  /// السيشن بدأت ولسه في عدّاد البداية (٣-٢-١).
  bool get isCountingDown => isRunning && currentPosition <= 0;

  /// السؤال اللي الكل عليه دلوقتي، أو null لو لسه في العدّاد.
  SessionQuestion? get currentQuestion {
    for (final q in questions) {
      if (q.position == currentPosition) return q;
    }
    return null;
  }

  factory SessionState.fromJson(Map<String, dynamic> json) {
    final questions = (json['questions'] as List?) ?? const [];
    final answers = (json['answers'] as List?) ?? const [];
    return SessionState(
      status: (json['status'] as String?) ?? 'lobby',
      secondsLeft: (json['seconds_left'] as num?)?.toInt() ?? 0,
      questions: questions
          .whereType<Map>()
          .map((q) => SessionQuestion.fromJson(Map<String, dynamic>.from(q)))
          .toList(),
      answers: answers
          .whereType<Map>()
          .map((a) => SessionAnswer.fromJson(Map<String, dynamic>.from(a)))
          .toList(),
      myScore: (json['my_score'] as num?)?.toInt() ?? 0,
      myCorrect: (json['my_correct'] as num?)?.toInt() ?? 0,
      isHost: json['is_host'] == true,
      currentPosition: (json['current_position'] as num?)?.toInt() ?? 0,
      secondsLeftInQuestion:
          (json['seconds_left_in_question'] as num?)?.toInt() ?? 0,
      perQuestionSeconds: (json['per_question_seconds'] as num?)?.toInt() ?? 0,
      countdownSeconds: (json['countdown_seconds'] as num?)?.toInt() ?? 0,
      questionCount: (json['question_count'] as num?)?.toInt() ?? 0,
    );
  }
}

/// صف في الترتيب النهائي.
class SessionStanding {
  const SessionStanding({
    required this.rank,
    required this.name,
    required this.score,
    required this.correct,
    required this.answered,
  });

  final int rank;
  final String name;
  final int score;
  final int correct;

  /// عدد الأسئلة اللي اللاعب جاوبها (صح + غلط).
  final int answered;

  /// عدد الإجابات الغلط = اللي جاوبه ناقص اللي صح.
  int get wrong => answered - correct;

  factory SessionStanding.fromJson(Map<String, dynamic> json) {
    return SessionStanding(
      rank: (json['rank'] as num?)?.toInt() ?? 0,
      name: (json['name'] as String?) ?? '',
      score: (json['score'] as num?)?.toInt() ?? 0,
      correct: (json['correct'] as num?)?.toInt() ?? 0,
      answered: (json['answered'] as num?)?.toInt() ?? 0,
    );
  }
}

/// رصيد الجوالات: نقاط السيشن للطالب، منفصلة عن نقاط اللعب الفردي.
class SessionWallet {
  const SessionWallet({
    required this.points,
    required this.wins,
    required this.sessionsPlayed,
  });

  final int points;
  final int wins;
  final int sessionsPlayed;

  factory SessionWallet.fromJson(Map<String, dynamic> json) {
    return SessionWallet(
      points: (json['points'] as num?)?.toInt() ?? 0,
      wins: (json['wins'] as num?)?.toInt() ?? 0,
      sessionsPlayed: (json['sessions_played'] as num?)?.toInt() ?? 0,
    );
  }
}
