import '../../../core/errors/app_failure.dart';
import '../domain/auth_repository.dart';
import '../domain/student_account.dart';
import '../domain/student_session.dart';
import 'auth_local_store.dart';
import 'auth_remote_data_source.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({required this.local, required this.remote});

  final AuthLocalStore local;
  final AuthRemoteDataSource remote;

  @override
  Future<StudentSession?> restoreSession() async => local.read();

  @override
  Future<StudentSession> signUp({
    required String name,
    required String password,
    required int grade,
    required String schoolType,
  }) async {
    final trimmedName = name.trim();
    final trimmedPassword = password.trim();
    if (trimmedName.isEmpty || trimmedPassword.length < 4) {
      throw const AppFailure(FailureCode.invalidCredentials);
    }
    final session = await remote.signUp(
      name: trimmedName,
      password: trimmedPassword,
      grade: grade,
      schoolType: schoolType,
    );
    await local.write(session);
    return session;
  }

  @override
  Future<StudentSession> signIn({
    required String name,
    required String loginNo,
    required String password,
  }) async {
    final trimmedName = name.trim();
    final trimmedNo = loginNo.trim();
    final trimmedPassword = password.trim();
    if (trimmedName.isEmpty || trimmedNo.isEmpty || trimmedPassword.isEmpty) {
      throw const AppFailure(FailureCode.invalidCredentials);
    }
    final session = await remote.signIn(
      name: trimmedName,
      loginNo: trimmedNo,
      password: trimmedPassword,
    );
    await local.write(session);
    return session;
  }

  @override
  Future<StudentAccount> myAccount(String token) => remote.myAccount(token);

  @override
  Future<void> changePassword({
    required String token,
    required String oldPassword,
    required String newPassword,
  }) async {
    if (newPassword.trim().length < 4) {
      throw const AppFailure(FailureCode.invalidCredentials);
    }
    await remote.changePassword(
      token: token,
      oldPassword: oldPassword,
      newPassword: newPassword,
    );
  }

  @override
  Future<void> signOut() async {
    final session = local.read();
    if (session != null) await remote.logout(session.token);
    await local.clear();
  }
}
