/// One subject's share of the report: how many questions were answered and how
/// many were right.
class SubjectReport {
  const SubjectReport({
    required this.subjectId,
    required this.answered,
    required this.correct,
    required this.accuracy,
  });

  final String subjectId;
  final int answered;
  final int correct;

  /// 0 to 100, as the server worked it out.
  final int accuracy;

  factory SubjectReport.fromJson(Map<String, dynamic> json) => SubjectReport(
        subjectId: json['subject_id'] as String? ?? '',
        answered: (json['answered'] as num?)?.toInt() ?? 0,
        correct: (json['correct'] as num?)?.toInt() ?? 0,
        accuracy: (json['accuracy'] as num?)?.toInt() ?? 0,
      );
}

/// A lesson the student keeps getting wrong, for "دروس محتاجة مراجعة".
class LessonReport {
  const LessonReport({
    required this.subjectId,
    required this.unit,
    required this.lesson,
    required this.wrong,
  });

  final String subjectId;
  final String unit;
  final String lesson;
  final int wrong;

  factory LessonReport.fromJson(Map<String, dynamic> json) => LessonReport(
        subjectId: json['subject_id'] as String? ?? '',
        unit: json['unit'] as String? ?? '',
        lesson: json['lesson'] as String? ?? '',
        wrong: (json['wrong'] as num?)?.toInt() ?? 0,
      );
}

/// Everything the performance screen shows, as `student_report` returned it.
///
/// The numbers are the server's, from the same ledger the points came from. The
/// phone adds nothing up itself, so the report can never disagree with the
/// balance.
class StudentReport {
  const StudentReport({
    required this.answered,
    required this.correct,
    required this.accuracy,
    required this.points,
    required this.days,
    required this.hintsFree,
    required this.hintsPaid,
    required this.subjects,
    required this.lessons,
  });

  final int answered;
  final int correct;
  final int accuracy;
  final int points;
  final int days;

  /// Hints taken on their own (the first one on a question, which is free).
  final int hintsFree;

  /// Hints that cost points (the second one on a question).
  final int hintsPaid;

  final List<SubjectReport> subjects;
  final List<LessonReport> lessons;

  bool get isEmpty => answered == 0;

  factory StudentReport.fromJson(Map<String, dynamic> json) {
    final overall =
        (json['overall'] as Map?)?.cast<String, dynamic>() ?? const {};
    List<Map<String, dynamic>> rows(Object? value) => [
          for (final row in (value as List? ?? const []))
            if (row is Map) row.cast<String, dynamic>(),
        ];
    return StudentReport(
      answered: (overall['answered'] as num?)?.toInt() ?? 0,
      correct: (overall['correct'] as num?)?.toInt() ?? 0,
      accuracy: (overall['accuracy'] as num?)?.toInt() ?? 0,
      points: (overall['points'] as num?)?.toInt() ?? 0,
      days: (overall['days'] as num?)?.toInt() ?? 0,
      hintsFree: (overall['hints_free'] as num?)?.toInt() ?? 0,
      hintsPaid: (overall['hints_paid'] as num?)?.toInt() ?? 0,
      subjects: [
        for (final row in rows(json['subjects'])) SubjectReport.fromJson(row)
      ],
      lessons: [
        for (final row in rows(json['lessons'])) LessonReport.fromJson(row)
      ],
    );
  }
}
