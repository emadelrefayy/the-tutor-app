/// هدف النهاردة: نقاط اليوم كما حسبها السيرفر.
///
/// Nothing here is computed on the phone. The day, the points and the target
/// all come from `student_day`, so the bar a student sees matches the points
/// the server actually gave them — and it resets when the server's day turns,
/// not when the phone thinks midnight is.
class DailyGoal {
  const DailyGoal({
    required this.day,
    required this.points,
    required this.answered,
    required this.correct,
    required this.goal,
    required this.done,
  });

  /// The server's game day this figure belongs to.
  final DateTime? day;
  final int points;
  final int answered;
  final int correct;

  /// الهدف اليومي بعدد الأسئلة (مش بالنقاط). عماد حدّده ١٥ سؤال، والقيمة
  /// بتيجي من `daily_goal_questions` على السيرفر، فالهدف بيتغيّر من غير بناء.
  final int goal;
  final bool done;

  /// How far along, 0 to 1, for the bar — بعدد الأسئلة اللي اتجاوبت.
  double get progress {
    if (goal <= 0) return 0;
    final value = answered / goal;
    return value < 0 ? 0 : (value > 1 ? 1 : value);
  }

  /// كام سؤال فاضل، مش أقل من صفر.
  int get remaining => answered >= goal ? 0 : goal - answered;

  factory DailyGoal.fromJson(Map<String, dynamic> json) {
    int number(Object? value) => value is num ? value.toInt() : 0;
    return DailyGoal(
      day: DateTime.tryParse(json['day'] as String? ?? ''),
      points: number(json['points']),
      answered: number(json['answered']),
      correct: number(json['correct']),
      goal: number(json['goal']),
      done: json['done'] == true,
    );
  }
}
