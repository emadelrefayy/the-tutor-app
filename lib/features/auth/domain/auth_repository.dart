import 'student_session.dart';

/// What the app can do about identity.
///
/// There is deliberately no `listStudents` here. The app never holds a student
/// list, so there is nothing on a device to leak, and nothing for the app to
/// guess a name or a number from.
abstract class AuthRepository {
  /// The session saved on this device, if it is still valid.
  Future<StudentSession?> restoreSession();

  /// One server call: name + short number + PIN.
  Future<StudentSession> login({
    required String name,
    required String number,
    required String pin,
  });

  Future<void> signOut();
}
