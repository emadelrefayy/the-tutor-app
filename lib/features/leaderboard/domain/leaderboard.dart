/// One row on a board. Only the display name is ever shown; a student's short
/// number and their PIN never reach a client after login.
class LeaderboardEntry {
  const LeaderboardEntry({
    required this.studentId,
    required this.displayName,
    required this.grade,
    required this.points,
    required this.rank,
  });

  final String studentId;
  final String displayName;
  final int grade;
  /// Points this student earned this week, added up by the server from
  /// attempts. Never a number that arrived from a phone.
  final int points;
  final int rank;

  factory LeaderboardEntry.fromRow(Map<String, dynamic> row) {
    return LeaderboardEntry(
      studentId: row['student_id'] as String,
      displayName: row['display_name'] as String? ?? '',
      grade: (row['grade'] as num).toInt(),
      points: (row['points'] as num?)?.toInt() ?? 0,
      rank: (row['rank'] as num).toInt(),
    );
  }
}

class GradeBoard {
  const GradeBoard({required this.grade, required this.entries});

  final int grade;
  final List<LeaderboardEntry> entries;
}

/// The whole board picture, from one server call: a board per grade plus one
/// overall board that is labelled as such in the UI.
class Leaderboard {
  const Leaderboard({
    required this.grades,
    required this.overall,
    required this.asOf,
  });

  /// Grade 1 to 6, in order, empty boards included.
  final List<GradeBoard> grades;

  /// Everyone, across all grades. Always shown under a clear "all grades"
  /// label so nobody mistakes it for their own board.
  final List<LeaderboardEntry> overall;
  final DateTime asOf;

  static const List<int> allGrades = [1, 2, 3, 4, 5, 6];

  factory Leaderboard.fromRows(List<Map<String, dynamic>> rows) {
    final byGrade = <int, List<LeaderboardEntry>>{};
    final overall = <LeaderboardEntry>[];
    for (final row in rows) {
      final entry = LeaderboardEntry.fromRow(row);
      if ((row['scope'] as String? ?? 'grade') == 'overall') {
        overall.add(entry);
      } else {
        byGrade.putIfAbsent(entry.grade, () => []).add(entry);
      }
    }
    return Leaderboard(
      grades: allGrades
          .map((grade) => GradeBoard(
                grade: grade,
                entries: byGrade[grade] ?? const [],
              ))
          .toList(),
      overall: overall,
      asOf: DateTime.now(),
    );
  }

  GradeBoard boardFor(int grade) => grades.firstWhere(
        (board) => board.grade == grade,
        orElse: () => GradeBoard(grade: grade, entries: const []),
      );

  LeaderboardEntry? placeOf(String studentId, {required bool overall}) {
    final entries = overall
        ? this.overall
        : grades
            .expand((board) => board.entries)
            .where((entry) => entry.studentId == studentId);
    for (final entry in entries) {
      if (entry.studentId == studentId) return entry;
    }
    return null;
  }
}
