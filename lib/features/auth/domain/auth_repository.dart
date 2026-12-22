import 'student_account.dart';
import 'student_session.dart';

/// What the app can do about identity.
///
/// There is deliberately no `listStudents` here. The app never holds a student
/// list, so there is nothing on a device to leak, and nothing for the app to
/// guess a name or a number from.
abstract class AuthRepository {
  /// The session saved on this device, if it is still valid.
  Future<StudentSession?> restoreSession();

  /// تسجيل جديد: السيرفر يولّد رقم دخول ويرجّعه مع الجلسة.
  Future<StudentSession> signUp({
    required String name,
    required String password,
    required int grade,
    required String schoolType,
  });

  /// دخول: الاسم + رقم اللعبة + الباسورد.
  Future<StudentSession> signIn({
    required String name,
    required String loginNo,
    required String password,
  });

  /// بيانات الحساب لصاحبه: الاسم والصف ونوع المدرسة ورقم اللعبة.
  Future<StudentAccount> myAccount(String token);

  /// تغيير الباسورد: القديم لازم يطابق.
  Future<void> changePassword({
    required String token,
    required String oldPassword,
    required String newPassword,
  });

  /// تغيير اسم الطالب. الاسم هو نفسه اسم الدخول، فالجلسة المحفوظة بتتحدّث.
  Future<StudentSession> updateName({
    required StudentSession session,
    required String name,
  });

  Future<void> signOut();
}
