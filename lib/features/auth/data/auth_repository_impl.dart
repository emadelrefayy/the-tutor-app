import '../../../core/errors/app_failure.dart';
import '../domain/auth_repository.dart';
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
  Future<StudentSession> login({
    required String name,
    required String number,
    required String pin,
  }) async {
    final trimmedName = name.trim();
    final trimmedNumber = number.trim();
    final trimmedPin = pin.trim();
    if (trimmedName.isEmpty || trimmedNumber.isEmpty || trimmedPin.isEmpty) {
      throw const AppFailure(FailureCode.invalidCredentials);
    }
    final session = await remote.login(
      name: trimmedName,
      number: trimmedNumber,
      pin: trimmedPin,
    );
    await local.write(session);
    return session;
  }

  @override
  Future<void> signOut() async {
    final session = local.read();
    if (session != null) await remote.logout(session.token);
    await local.clear();
  }
}
