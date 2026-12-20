/// One row of this week's ladder, as the teacher sees it.
///
/// The points are the same ones the student's board shows: added up by the
/// server from `attempts`. Attendance is the count of days the student actually
/// answered something this week, which is what the star is built on.
class WeekBoardRow {
  const WeekBoardRow({
    required this.place,
    required this.studentId,
    required this.displayName,
    required this.grade,
    required this.weekPoints,
    required this.daysPlayed,
    required this.correct,
    required this.answered,
  });

  final int place;
  final String studentId;
  final String displayName;
  final int grade;
  final int weekPoints;
  final int daysPlayed;
  final int correct;
  final int answered;

  factory WeekBoardRow.fromJson(Map<String, dynamic> json) => WeekBoardRow(
        place: (json['place'] as num?)?.toInt() ?? 0,
        studentId: json['student_id'] as String? ?? '',
        displayName: json['display_name'] as String? ?? '',
        grade: (json['grade'] as num?)?.toInt() ?? 0,
        weekPoints: (json['week_points'] as num?)?.toInt() ?? 0,
        daysPlayed: (json['days_played'] as num?)?.toInt() ?? 0,
        correct: (json['correct'] as num?)?.toInt() ?? 0,
        answered: (json['answered'] as num?)?.toInt() ?? 0,
      );
}
