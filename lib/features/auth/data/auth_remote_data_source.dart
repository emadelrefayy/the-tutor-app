import '../../../core/errors/app_failure.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/supabase/typed_client.dart';
import '../domain/student_account.dart';
import '../domain/student_session.dart';

/// الحساب: تسجيل جديد (`student_sign_up`)، دخول (`student_sign_in`)،
/// وبياناتي (`my_account`).
///
/// السيرفر هو اللي بيولّد رقم اللعبة، وبيحفظه مشفّر + هاش للبحث. الباسورد
/// بيتحفظ bcrypt ومش بيرجع للجهاز أبدًا.
class AuthRemoteDataSource {
  AuthRemoteDataSource(this._rpc);

  final TypedRpc _rpc;

  Future<StudentSession> signUp({
    required String name,
    required String password,
    required int grade,
    required String schoolType,
  }) async {
    final data = await guardServerCall(() => _rpc.call<Map<String, dynamic>>(
          'student_sign_up',
          params: {
            'p_name': name,
            'p_password': password,
            'p_grade': grade,
            'p_school_type': schoolType,
          },
          parse: (data) => (data as Map).cast<String, dynamic>(),
        ));
    final error = data['error'];
    if (error is String) throw AppFailure.fromServer(error);
    return _session(data);
  }

  Future<StudentSession> signIn({
    required String name,
    required String loginNo,
    required String password,
  }) async {
    final data = await guardServerCall(() => _rpc.call<Map<String, dynamic>>(
          'student_sign_in',
          params: {
            'p_name': name,
            'p_login_no': loginNo,
            'p_password': password,
          },
          parse: (data) => (data as Map).cast<String, dynamic>(),
        ));
    final error = data['error'];
    if (error is String) throw AppFailure.fromServer(error);
    return _session(data);
  }

  Future<StudentAccount> myAccount(String token) async {
    final data = await guardServerCall(() => _rpc.call<Map<String, dynamic>>(
          'my_account',
          params: {'p_token': token},
          parse: (data) => (data as Map).cast<String, dynamic>(),
        ));
    return StudentAccount.fromJson(data);
  }

  Future<void> changePassword({
    required String token,
    required String oldPassword,
    required String newPassword,
  }) async {
    final data = await guardServerCall(() => _rpc.call<Map<String, dynamic>>(
          'change_password',
          params: {
            'p_token': token,
            'p_old': oldPassword,
            'p_new': newPassword,
          },
          parse: (data) => (data as Map).cast<String, dynamic>(),
        ));
    final error = data['error'];
    if (error is String) throw AppFailure.fromServer(error);
  }

  /// تغيير الاسم من التطبيق. السيرفر بيرفض الاسم القصير أو المكرر في نفس
  /// الصف، وبيرجع `display_name` اللي اتخزن.
  Future<String> updateName({
    required String token,
    required String name,
  }) async {
    final data = await guardServerCall(() => _rpc.call<Map<String, dynamic>>(
          'student_update_name',
          params: {
            'p_token': token,
            'p_name': name,
          },
          parse: (data) => (data as Map).cast<String, dynamic>(),
        ));
    final error = data['error'];
    if (error is String) throw AppFailure.fromServer(error);
    return data['display_name'] as String? ?? name;
  }

  StudentSession _session(Map<String, dynamic> data) =>
      StudentSession.fromJson({
        ...data,
        'signed_in_at': DateTime.now().toUtc().toIso8601String(),
      });

  /// Ends the session server-side so a stolen token stops working.
  Future<void> logout(String token) async {
    try {
      await _rpc.callVoid('student_logout', params: {'p_token': token});
    } on AppFailure {
      // A logout that cannot reach the server still clears the device. The
      // token expires on its own.
    }
  }
}
