/// One row in the teacher's dashboard.
///
/// This is the only place the short student number appears, and the only place
/// a balance is read for someone other than the signed-in student.
class RosterStudent {
  const RosterStudent({
    required this.studentId,
    required this.displayName,
    required this.grade,
    required this.studentNumber,
    required this.balance,
    required this.pinSet,
    this.lastSeenAt,
    this.loginNo,
    this.schoolType,
  });

  final String studentId;
  final String displayName;
  final int grade;

  /// The short number the student types at login. Teacher-only.
  final int studentNumber;
  final int balance;

  /// False until the student has claimed the row by choosing a PIN.
  final bool pinSet;
  final DateTime? lastSeenAt;

  /// رقم الدخول اللي الطالب بيكتبه مع اسمه. بييجي من دالة تانية على السيرفر،
  /// فممكن يكون null لو الدالة لسه ما اتنشرتش.
  final String? loginNo;

  /// 'government' أو 'languages'.
  final String? schoolType;

  /// بيرجّع نفس الطالب وبيحط عليه رقم الدخول ونوع المدرسة.
  /// (مش بنعدّل الكائن الأصلي لأنه const.)
  RosterStudent withLogin({String? loginNo, String? schoolType}) =>
      RosterStudent(
        studentId: studentId,
        displayName: displayName,
        grade: grade,
        studentNumber: studentNumber,
        balance: balance,
        pinSet: pinSet,
        lastSeenAt: lastSeenAt,
        loginNo: loginNo,
        schoolType: schoolType,
      );

  factory RosterStudent.fromJson(Map<String, dynamic> json) => RosterStudent(
        studentId: json['student_id'] as String,
        displayName: json['display_name'] as String? ?? '',
        grade: (json['grade'] as num).toInt(),
        studentNumber: (json['student_no'] as num).toInt(),
        balance: (json['balance'] as num?)?.toInt() ?? 0,
        pinSet: json['pin_set'] as bool? ?? false,
        lastSeenAt: DateTime.tryParse(json['last_seen_at'] as String? ?? ''),
      );
}

class TeacherRoster {
  const TeacherRoster({required this.students, required this.onlineCount});

  final List<RosterStudent> students;
  final int onlineCount;
}
