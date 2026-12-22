import 'package:exam_night/features/auth/domain/auth_repository.dart';
import 'package:exam_night/features/auth/domain/student_account.dart';
import 'package:exam_night/features/auth/domain/student_session.dart';

/// حساب وهمي للاختبارات: تسجيل ودخول من غير سيرفر.
class FakeAuth implements AuthRepository {
  FakeAuth(
      {this.displayName = 'إيماد', this.grade = 4, this.loginNo = '123456'});

  final String displayName;
  final int grade;
  final String loginNo;
  String? lastPassword;
  String? lastName;

  StudentSession _session() => StudentSession(
        token: 'fake-token',
        studentId: 'fake-student',
        displayName: displayName,
        grade: grade,
        loginNo: loginNo,
        schoolType: 'government',
        signedInAt: DateTime.utc(2026, 12, 22),
      );

  @override
  Future<StudentSession?> restoreSession() async => _session();

  @override
  Future<StudentSession> signUp({
    required String name,
    required String password,
    required int grade,
    required String schoolType,
  }) async {
    lastPassword = password;
    return _session();
  }

  @override
  Future<StudentSession> signIn({
    required String name,
    required String loginNo,
    required String password,
  }) async {
    lastPassword = password;
    return _session();
  }

  @override
  Future<StudentAccount> myAccount(String token) async => StudentAccount(
        displayName: displayName,
        grade: grade,
        loginNo: loginNo,
        schoolType: 'government',
      );

  @override
  Future<void> changePassword({
    required String token,
    required String oldPassword,
    required String newPassword,
  }) async {
    lastPassword = newPassword;
  }

  @override
  Future<StudentSession> updateName({
    required StudentSession session,
    required String name,
  }) async {
    lastName = name;
    return session.copyWith(displayName: name);
  }

  @override
  Future<void> signOut() async {}
}
