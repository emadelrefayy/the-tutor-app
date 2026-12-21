/// One question the student got wrong, kept on the phone.
///
/// The old game kept up to eighty of these, each with a counter of how many
/// times it was missed, and built "راجع أخطائي" from them. They are a study
/// aid, not a score: nothing here ever adds or removes a point.
class Mistake {
  const Mistake({
    required this.questionId,
    required this.subjectId,
    required this.grade,
    required this.times,
    required this.lastWrongAt,
  });

  final String questionId;
  final String subjectId;
  final int grade;

  /// How many times this question was answered wrong.
  final int times;
  final DateTime lastWrongAt;

  Mistake again(DateTime at) => Mistake(
        questionId: questionId,
        subjectId: subjectId,
        grade: grade,
        times: times + 1,
        lastWrongAt: at,
      );

  Map<String, dynamic> toJson() => {
        'question_id': questionId,
        'subject_id': subjectId,
        'grade': grade,
        'times': times,
        'last_wrong_at': lastWrongAt.toIso8601String(),
      };

  factory Mistake.fromJson(Map<String, dynamic> json) => Mistake(
        questionId: json['question_id'] as String? ?? '',
        subjectId: json['subject_id'] as String? ?? '',
        grade: (json['grade'] as num?)?.toInt() ?? 0,
        times: (json['times'] as num?)?.toInt() ?? 1,
        lastWrongAt:
            DateTime.tryParse(json['last_wrong_at'] as String? ?? '') ??
                DateTime.utc(2026),
      );
}
