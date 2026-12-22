import '../domain/honour_entry_row.dart';
import '../domain/roster_student.dart';
import '../domain/student_login.dart';
import '../domain/teacher_repository.dart';
import '../domain/week_board_row.dart';
import 'teacher_remote_data_source.dart';

class TeacherRepositoryImpl implements TeacherRepository {
  TeacherRepositoryImpl(this.remote);

  final TeacherRemoteDataSource remote;

  @override
  Future<TeacherRoster> roster(String teacherKey) async {
    var students = await remote.roster(teacherKey);

    // أرقام الدخول بتيجي من دالة تانية. لو الدالة لسه ما اتنشرتش على السيرفر
    // (ترحيل جديد)، اللوحة بتفضل شغالة زي ما هي والرقم بس هو اللي بيغيب —
    // مفيش سبب إن المدرّس يخسر الطلبة كلهم عشان رقم.
    try {
      final logins = await remote.loginNumbers(teacherKey);
      final byId = <String, StudentLogin>{
        for (final login in logins) login.studentId: login,
      };
      students = [
        for (final student in students)
          byId.containsKey(student.studentId)
              ? student.withLogin(
                  loginNo: byId[student.studentId]!.loginNo,
                  schoolType: byId[student.studentId]!.schoolType,
                )
              : student,
      ];
    } catch (_) {
      // الشكل القديم للوحة: من غير أرقام دخول.
    }

    final cutoff = DateTime.now().toUtc().subtract(const Duration(seconds: 90));
    final online = students
        .where((student) =>
            student.lastSeenAt != null &&
            student.lastSeenAt!.toUtc().isAfter(cutoff))
        .length;
    return TeacherRoster(students: students, onlineCount: online);
  }

  @override
  Future<RosterStudent> addStudent({
    required String teacherKey,
    required String name,
    required int grade,
  }) {
    return remote.addStudent(teacherKey: teacherKey, name: name, grade: grade);
  }

  @override
  Future<void> resetPin({
    required String teacherKey,
    required String studentId,
  }) {
    return remote.resetPin(teacherKey: teacherKey, studentId: studentId);
  }

  @override
  Future<List<WeekBoardRow>> weekBoard(String teacherKey) {
    return remote.weekBoard(teacherKey);
  }

  @override
  Future<List<HonourEntryRow>> honourEntries(String teacherKey) {
    return remote.honourEntries(teacherKey);
  }

  @override
  Future<void> recordConsent({
    required String teacherKey,
    required String entryId,
    required String reference,
  }) {
    return remote.recordConsent(
      teacherKey: teacherKey,
      entryId: entryId,
      reference: reference,
    );
  }

  @override
  Future<void> reviewHonourPhoto({
    required String teacherKey,
    required String entryId,
    required bool approve,
    String? reason,
  }) {
    return remote.reviewHonourPhoto(
      teacherKey: teacherKey,
      entryId: entryId,
      approve: approve,
      reason: reason,
    );
  }

  @override
  Future<void> grantHonour({
    required String teacherKey,
    required String studentId,
    required String achievement,
  }) {
    return remote.grantHonour(
      teacherKey: teacherKey,
      studentId: studentId,
      achievement: achievement,
    );
  }
}
