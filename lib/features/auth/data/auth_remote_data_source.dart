import '../../../core/errors/app_failure.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/supabase/typed_client.dart';
import '../domain/student_session.dart';

/// The only login path: `student_login(name, number, pin)`.
///
/// The server hashes the PIN, compares it, and returns a session token plus the
/// display name and grade. It never returns the PIN, and it never returns the
/// short student number: once a student is signed in, their number is not on
/// their device at all.
class AuthRemoteDataSource {
  AuthRemoteDataSource(this._rpc);

  final TypedRpc _rpc;

  Future<StudentSession> login({
    required String name,
    required String number,
    required String pin,
  }) async {
    final data = await guardServerCall(() => _rpc.call<Map<String, dynamic>>(
          'student_login',
          params: {'p_name': name, 'p_number': number, 'p_pin': pin},
          parse: (data) => (data as Map).cast<String, dynamic>(),
        ));
    // A refusal comes back as {"error": "..."} rather than as a thrown error:
    // the server has to be able to count a failed attempt and log it, and a
    // raised exception would roll that write back.
    final error = data['error'];
    if (error is String) throw AppFailure.fromServer(error);
    return StudentSession.fromJson({
      ...data,
      'signed_in_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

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
