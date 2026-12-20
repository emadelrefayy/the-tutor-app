import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/errors/app_failure.dart';
import '../domain/student_session.dart';

/// Who is signed in on this device, if anyone.
class AuthController extends StateNotifier<AsyncValue<StudentSession?>> {
  AuthController(this._ref) : super(const AsyncValue.loading()) {
    _restore();
  }

  final Ref _ref;

  Future<void> _restore() async {
    final repository = _ref.read(authRepositoryProvider);
    try {
      state = AsyncValue.data(await repository.restoreSession());
    } catch (error, stack) {
      state = AsyncValue.error(error, stack);
    }
  }

  Future<void> signIn({
    required String name,
    required String number,
    required String pin,
  }) async {
    state = const AsyncValue.loading();
    try {
      final session = await _ref.read(authRepositoryProvider).login(
            name: name,
            number: number,
            pin: pin,
          );
      state = AsyncValue.data(session);
    } on AppFailure catch (error, stack) {
      state = AsyncValue.error(error, stack);
    } catch (error, stack) {
      state = AsyncValue.error(error, stack);
    }
  }

  Future<void> signOut() async {
    await _ref.read(authRepositoryProvider).signOut();
    state = const AsyncValue.data(null);
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AsyncValue<StudentSession?>>((ref) {
  return AuthController(ref);
});

/// The signed-in student, or null. Screens that need a session read this.
final currentSessionProvider = Provider<StudentSession?>((ref) {
  return ref.watch(authControllerProvider).valueOrNull;
});
