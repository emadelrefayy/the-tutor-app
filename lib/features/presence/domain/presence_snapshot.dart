/// Where a presence answer came from. Shown in the UI only in the teacher
/// dashboard, so he can tell a real live count from the fallback.
enum PresenceSource { realtime, heartbeat, unknown }

class OnlineStudent {
  const OnlineStudent({
    required this.studentId,
    required this.displayName,
    required this.grade,
  });

  final String studentId;
  final String displayName;
  final int grade;

  factory OnlineStudent.fromJson(Map<String, dynamic> json) => OnlineStudent(
        studentId: json['student_id']?.toString() ?? '',
        displayName: json['display_name'] as String? ?? '',
        grade: (json['grade'] as num?)?.toInt() ?? 0,
      );
}

/// Who is in the room right now.
class PresenceSnapshot {
  const PresenceSnapshot({
    required this.online,
    required this.source,
    required this.updatedAt,
  });

  const PresenceSnapshot.empty()
      : online = const [],
        source = PresenceSource.unknown,
        updatedAt = null;

  final List<OnlineStudent> online;
  final PresenceSource source;
  final DateTime? updatedAt;

  int get count => online.length;

  int countForGrade(int grade) =>
      online.where((student) => student.grade == grade).length;
}
