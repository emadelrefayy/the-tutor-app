import '../../characters/domain/character.dart';
import '../../school/domain/school_type.dart';
import 'written_safety.dart';

/// The first grade that may be asked to type an answer.
///
/// Emad's rule: grade one is multiple choice only, and from grade two upward a
/// written question is allowed where the bank marks it written, because the
/// game should stay close to how the book asks. This constant is the whole
/// rule: change it and nothing else.
const int firstGradeWithWrittenQuestions = 2;

/// How a question is answered.
///
/// `choice` shows its options and the student picks one. `written` shows a box
/// and the student types the answer; the server compares it with the accepted
/// answers that came with the question. `trueFalse` is the ministry's own
/// "صح / خطأ" activity: one statement and two buttons, graded by index like a
/// choice question, never by text.
enum QuestionKind {
  choice('choice'),
  written('written'),
  trueFalse('true_false');

  const QuestionKind(this.key);

  /// The word the pack and the database use.
  final String key;

  static QuestionKind fromKey(String? key) {
    if (key == written.key) return written;
    if (key == trueFalse.key) return trueFalse;
    return choice;
  }

  /// هل السؤال بيتجاوب عليه بضغطة على بديل (اختيار أو صح/خطأ)؟
  bool get isPicked => this != written;
}

/// One question. Kept generic on purpose: the fields a question needs are the
/// ones a quiz engine reads, and adding a subject or a unit is data, not code.
class Question {
  const Question({
    required this.id,
    required this.subjectId,
    required this.grade,
    required this.unit,
    required this.lesson,
    this.term = 2,
    required this.difficulty,
    required this.prompt,
    required this.options,
    required this.correctIndex,
    this.acceptedIndices = const [],
    this.kind = QuestionKind.choice,
    this.acceptedAnswers = const [],
    this.explanation = '',
    this.imagePath,
    this.lang = 'ar',
  });

  final String id;
  final String subjectId;
  final int grade;
  final String unit;
  final String lesson;

  /// Which school term the question belongs to. The bank is written per term,
  /// so a question from term one and a question from term two can both be in
  /// the pack without a second table.
  final int term;

  /// 1 easy, 2 medium, 3 hard. The game decides what a round draws.
  final int difficulty;
  final String prompt;
  final List<String> options;
  final int correctIndex;

  /// خيارات تانية بتتحسب صح كمان، لأنها نفس القيمة مكتوبة بشكل مختلف (شكل
  /// مختصر وشكل غير مختصر). الخيار الأساسي لسه `correctIndex`، والقايمة دي
  /// بتيجي من السيرفر — مفيش حد بيخمّنها على الجهاز.
  final List<int> acceptedIndices;

  /// هل الخيار ده يعتبر صح؟ (الخيار الأساسي أو أي شكل متكافئ معتمد).
  bool acceptsOption(int index) =>
      index == correctIndex || acceptedIndices.contains(index);

  /// Choice or written. A written question has no options to show.
  final QuestionKind kind;

  /// The answers a written question accepts, the plain one first. Only the
  /// server decides whether what a child typed matches one of them.
  final List<String> acceptedAnswers;
  final String explanation;

  /// Optional image, as an asset path or a URL.
  final String? imagePath;

  /// The language the question itself is written in: 'ar' or 'en'.
  ///
  /// It comes from the id on the server (the file the question was written
  /// from), never from guessing at the text. A language school studies maths
  /// and science in English; a government school in Arabic.
  final String lang;

  factory Question.fromJson(Map<String, dynamic> json) {
    final options = (json['options'] as List?)?.cast<Object?>() ?? const [];
    return Question(
      id: json['id'].toString(),
      subjectId: json['subject_id'] as String? ?? 'general',
      grade: (json['grade'] as num?)?.toInt() ?? 1,
      unit: json['unit'] as String? ?? '',
      lesson: json['lesson'] as String? ?? '',
      term: (json['term'] as num?)?.toInt() ?? 2,
      difficulty: (json['difficulty'] as num?)?.toInt() ?? 1,
      prompt: json['prompt'] as String? ?? '',
      options: options.map((option) => option?.toString() ?? '').toList(),
      correctIndex: (json['correct_index'] as num?)?.toInt() ?? 0,
      acceptedIndices: ((json['accepted_indices'] as List?)?.cast<Object?>() ??
              const [])
          .map((index) => (index as num?)?.toInt())
          .whereType<int>()
          .toList(),
      kind: QuestionKind.fromKey(json['kind'] as String?),
      acceptedAnswers: ((json['accepted_answers'] as List?)
                  ?.cast<Object?>() ??
              const [])
          .map((answer) => answer?.toString() ?? '')
          .toList(),
      explanation: json['explanation'] as String? ?? '',
      imagePath: json['image_path'] as String?,
      lang: (json['lang'] as String?) == 'en' ? 'en' : 'ar',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'subject_id': subjectId,
        'grade': grade,
        'unit': unit,
        'lesson': lesson,
        'term': term,
        'difficulty': difficulty,
        'prompt': prompt,
        'options': options,
        'correct_index': correctIndex,
        'accepted_indices': acceptedIndices,
        'kind': kind.key,
        'accepted_answers': acceptedAnswers,
        'explanation': explanation,
        'image_path': imagePath,
        'lang': lang,
      };
}

class Subject {
  const Subject({
    required this.id,
    required this.name,
    required this.characterId,
  });

  final String id;
  final String name;
  final String characterId;

  factory Subject.fromJson(Map<String, dynamic> json) => Subject(
        id: json['id'] as String,
        name: json['name'] as String,
        characterId: json['character_id'] as String? ?? '',
      );
}

/// Everything the game needs that is not code: questions, subjects and
/// characters. Downloaded once, stored on the device, and used offline.
class ContentPack {
  const ContentPack({
    required this.version,
    required this.label,
    required this.schemaVersion,
    required this.publishedAt,
    required this.subjects,
    required this.questions,
    required this.characters,
    this.grade,
    this.studentId,
    this.downloaded = false,
  });

  final int version;
  final String label;

  /// Format version. A pack whose schema version this build does not know is
  /// ignored and the cached pack stays in use.
  final int schemaVersion;
  final DateTime publishedAt;
  final List<Subject> subjects;
  final List<Question> questions;
  final List<Character> characters;

  /// The grade this pack holds questions for. Null for the starter pack, which
  /// carries a little of every grade so a first run has something to play.
  final int? grade;

  /// True when this pack came down from the server, false when it is the copy
  /// shipped inside the app. The difference is shown to the student: the
  /// starter is a taste, not the bank.
  final bool downloaded;

  /// صاحب البنك المحفوظ. البنك مربوط بـ(الطالب، الصف، نسخة البنك): لو التليفون
  /// نفسه فتحه طالب تاني أو الصف اتغير، البنك القديم بيتشال ويتنزّل بنك صاحبه.
  final String? studentId;

  /// The subjects a language school studies in English. Every other subject is
  /// in Arabic in both school types, so it is not filtered.
  static const List<String> languageSubjects = ['math', 'science'];

  /// The same pack, seen by one school type.
  ///
  /// Government: maths and science in Arabic only. Language: maths and science
  /// in English where the bank has an English version of that subject for that
  /// grade, and the Arabic one where it does not — a child should not lose a
  /// subject because its translation is missing. Every other subject is the
  /// same for both and passes through untouched.
  ContentPack forSchool(SchoolType type) {
    // المفتاح فيه الترم كمان: مادة ممكن يكون لها نسخة إنجليزي في الترم الأول
    // ومفيش في التاني. من غير الترم، أسئلة الترم التاني العربي كانت بتتشال
    // والمادة تختفي خالص من القايمة (خلل اتصلّح، ٢٦ ديسمبر ٢٠٢٦).
    final englishReady = <String>{
      for (final question in questions)
        if (question.lang == 'en')
          '${question.subjectId}:${question.grade}:${question.term}',
    };
    bool keep(Question question) {
      if (!languageSubjects.contains(question.subjectId)) return true;
      if (type == SchoolType.government) return question.lang == 'ar';
      if (question.lang == 'en') return true;
      // No English bank for this subject and grade: the Arabic one stands in.
      return !englishReady.contains(
          '${question.subjectId}:${question.grade}:${question.term}');
    }

    return ContentPack(
      version: version,
      label: label,
      schemaVersion: schemaVersion,
      publishedAt: publishedAt,
      subjects: subjects,
      questions: questions.where(keep).toList(),
      characters: characters,
      grade: grade,
      downloaded: downloaded,
    );
  }

  /// True when this subject is shown in Arabic to a language school because the
  /// English bank for that grade has not arrived. The screen says so in one
  /// line instead of pretending.
  bool isArabicStandIn(String subjectId, int grade, int term) {
    if (!languageSubjects.contains(subjectId)) return false;
    return !questions.any((question) =>
        question.subjectId == subjectId &&
        question.grade == grade &&
        question.term == term &&
        question.lang == 'en');
  }

  factory ContentPack.fromJson(Map<String, dynamic> json) {
    List<T> listOf<T>(String key, T Function(Map<String, dynamic>) parse) {
      final raw = json[key];
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map((item) => parse(item.cast<String, dynamic>()))
          .toList();
    }

    return ContentPack(
      version: (json['version'] as num?)?.toInt() ?? 0,
      label: json['label'] as String? ?? '',
      schemaVersion: (json['schema_version'] as num?)?.toInt() ?? 0,
      publishedAt:
          DateTime.tryParse(json['published_at'] as String? ?? '') ??
              DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      subjects: listOf('subjects', Subject.fromJson),
      questions: listOf('questions', Question.fromJson),
      characters: listOf('characters', Character.fromJson),
      grade: (json['grade'] as num?)?.toInt(),
      studentId: json['student_id'] as String?,
      // الحالة لازم تتحفظ مع الملف: من غيرها كل تشغيل جديد كان بيفتكر إن
      // البنك ناقص ويرجّع الشريط الأحمر والزرار بعد ما التحميل خلص.
      downloaded: json['downloaded'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'label': label,
        'schema_version': schemaVersion,
        'published_at': publishedAt.toIso8601String(),
        'subjects': subjects
            .map((subject) => {
                  'id': subject.id,
                  'name': subject.name,
                  'character_id': subject.characterId,
                })
            .toList(),
        'questions': questions.map((question) => question.toJson()).toList(),
        'characters': characters.map((character) => character.toJson()).toList(),
        'grade': grade,
        'student_id': studentId,
        'downloaded': downloaded,
      };

  /// The terms this pack actually holds questions for, in order.
  ///
  /// A term with nothing in it is not a choice a student should be offered:
  /// opening it would show an empty round.
  List<int> termsFor(int grade, {String? subjectId}) {
    final terms = questions
        .where((question) =>
            question.grade == grade &&
            (subjectId == null || question.subjectId == subjectId))
        .map((question) => question.term)
        .toSet()
        .toList()
      ..sort();
    return terms;
  }

  /// The term a round opens on.
  ///
  /// The rule Emad asked for: open on the term that has content for this
  /// grade, so nobody lands on an empty round. When both terms have content the
  /// earliest one wins, because the school year starts there. One line to
  /// change if the open term should follow the calendar instead.
  int? defaultTermFor(int grade, {String? subjectId}) {
    final terms = termsFor(grade, subjectId: subjectId);
    return terms.isEmpty ? null : terms.first;
  }

  /// أول سؤال من كل مادة من [subjectIds] لصف [grade] — أسئلة «تحدي اليوم».
  ///
  /// بيتخطى أي مادة مالهاش أسئلة في الصف ده بدل ما يقع، وبيرجّع ليستة فاضية
  /// لو مفيش ولا مادة ليها أسئلة. قبل كده الكود كان بياخد أول ترم لأي مادة
  /// في الباكدج، وأي مادة مالهاش أسئلة في الصف (زي Science لصف أولى) كانت
  /// بتوقّع الزرار وخلاص (باج، ٢٦ ديسمبر ٢٠٢٦).
  List<Question> dailyPick(
    int grade,
    List<String> subjectIds, {
    Set<String> locked = const <String>{},
  }) {
    final picked = <Question>[];
    for (final id in subjectIds) {
      if (locked.contains(id)) continue;
      final term = defaultTermFor(grade, subjectId: id);
      if (term == null) continue;
      final forSubject =
          playableFor(grade: grade, term: term, subjectId: id).toList();
      if (forSubject.isNotEmpty) picked.add(forSubject.first);
    }
    return picked;
  }

  /// The questions a round may draw: one grade, one term, no written question
  /// below [firstGradeWithWrittenQuestions], and no written question whose
  /// answer could be marked wrong while being right (see written_safety.dart).
  List<Question> playableFor({
    required int grade,
    required int term,
    String? subjectId,
  }) {
    return questionsFor(grade: grade, term: term, subjectId: subjectId)
        .where((question) {
      // صح/خطأ زي الاختيار: بيتجاوب بضغطة، ومفيش نص بيتقارن، فمفيش خطر
      // إن إجابة صح تتحسب غلط.
      if (question.kind.isPicked) return true;
      if (grade < firstGradeWithWrittenQuestions) return false;
      return writtenAnswerIsSafe(question.acceptedAnswers);
    }).toList();
  }

  /// The questions of a grade, a subject or a term, or any mix of the three.
  ///
  /// Term is here because one pack now carries both terms: the game switches
  /// between them, so it asks for the term it is about to play.
  List<Question> questionsFor({int? grade, String? subjectId, int? term}) {
    return questions
        .where((question) =>
            (grade == null || question.grade == grade) &&
            (term == null || question.term == term) &&
            (subjectId == null || question.subjectId == subjectId))
        .toList();
  }
}
