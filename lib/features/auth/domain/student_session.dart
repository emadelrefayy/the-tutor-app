/// A signed-in student.
///
/// Note what is missing on purpose: the short student number and the PIN are
/// never sent to a client after login. The number is the teacher's handle for
/// the student (it lives in the dashboard), and the PIN is hashed on the server
/// and never leaves it. The only identity the app can display is [displayName].
class StudentSession {
  const StudentSession({
    required this.token,
    required this.studentId,
    required this.displayName,
    required this.grade,
    required this.signedInAt,
  });

  /// Opaque session token issued by `student_login`. Stored on the device and
  /// sent with every call; the server stores only its hash.
  final String token;
  final String studentId;

  /// The name the student chose. The only identity shown in the UI.
  final String displayName;

  /// Grade 1 to 6.
  final int grade;
  final DateTime signedInAt;

  factory StudentSession.fromJson(Map<String, dynamic> json) {
    return StudentSession(
      token: json['token'] as String,
      studentId: json['student_id'] as String,
      displayName: json['display_name'] as String,
      grade: (json['grade'] as num).toInt(),
      signedInAt: DateTime.tryParse(json['signed_in_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'token': token,
        'student_id': studentId,
        'display_name': displayName,
        'grade': grade,
        'signed_in_at': signedInAt.toIso8601String(),
      };

  StudentSession copyWith({String? displayName, int? grade}) => StudentSession(
        token: token,
        studentId: studentId,
        displayName: displayName ?? this.displayName,
        grade: grade ?? this.grade,
        signedInAt: signedInAt,
      );
}
