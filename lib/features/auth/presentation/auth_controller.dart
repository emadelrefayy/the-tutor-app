import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../domain/student_account.dart';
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

  /// تسجيل جديد: السيرفر يولّد رقم اللعبة ويرجّعه، فبنحفظه مع الجلسة عشان
  /// الطالب يشوفه في «أنا» على طول.
  Future<void> signUp({
    required String name,
    required String password,
    required int grade,
    required String schoolType,
  }) async {
    _ref.read(sessionExpiredProvider.notifier).state = false;
    state = const AsyncValue.loading();
    try {
      state = AsyncValue.data(await _ref.read(authRepositoryProvider).signUp(
            name: name,
            password: password,
            grade: grade,
            schoolType: schoolType,
          ));
    } on AppFailure catch (error, stack) {
      state = AsyncValue.error(error, stack);
    } catch (error, stack) {
      state = AsyncValue.error(error, stack);
    }
  }

  Future<void> signIn({
    required String name,
    required String loginNo,
    required String password,
  }) async {
    _ref.read(sessionExpiredProvider.notifier).state = false;
    state = const AsyncValue.loading();
    try {
      state = AsyncValue.data(await _ref.read(authRepositoryProvider).signIn(
            name: name,
            loginNo: loginNo,
            password: password,
          ));
    } on AppFailure catch (error, stack) {
      state = AsyncValue.error(error, stack);
    } catch (error, stack) {
      state = AsyncValue.error(error, stack);
    }
  }

  /// تغيير اسم الطالب. الاسم هو نفسه اسم الدخول، فالجلسة (والمحفوظ على
  /// الموبايل) بيتحدّثوا بالاسم الجديد، والشاشات بتقرا من هنا.
  Future<void> rename(String name) async {
    final session = state.valueOrNull;
    if (session == null) return;
    final updated =
        await _ref.read(authRepositoryProvider).updateName(
              session: session,
              name: name,
            );
    state = AsyncValue.data(updated);
    // بيانات الحساب من السيرفر (والاسم فيها) بترجع من جديد.
    _ref.invalidate(myAccountProvider);
  }

  /// الجلسة بقت غير صالحة على السيرفر: بنمسحها من الموبايل، فالشاشة ترجع
  /// لشاشة الدخول. (من غير نداء `student_logout` — التوكن مرفوض أصلًا.)
  Future<void> expireSession() async {
    if (state.valueOrNull == null) return;
    _ref.read(sessionExpiredProvider.notifier).state = true;
    await _ref.read(authRepositoryProvider).signOut();
    state = const AsyncValue.data(null);
  }

  Future<void> signOut() async {
    await _ref.read(authRepositoryProvider).signOut();
    state = const AsyncValue.data(null);
  }
}

/// هل آخر خروج كان بسبب جلسة رفضها السيرفر؟ الشاشة بتقول للطالب السبب.
final sessionExpiredProvider = StateProvider<bool>((ref) => false);

final authControllerProvider =
    StateNotifierProvider<AuthController, AsyncValue<StudentSession?>>((ref) {
  return AuthController(ref);
});

/// The signed-in student, or null. Screens that need a session read this.
final currentSessionProvider = Provider<StudentSession?>((ref) {
  return ref.watch(authControllerProvider).valueOrNull;
});

/// بيانات الحساب من السيرفر: الاسم والصف ونوع المدرسة ورقم اللعبة.
///
/// المصدر الرسمي لرقم اللعبة، وبيتقرا في «أنا». لو الشبكة قطعت، الشاشة
/// بتستخدم اللي محفوظ مع الجلسة بدل ما تفضل فاضية.
final myAccountProvider = FutureProvider<StudentAccount?>((ref) async {
  final session = ref.watch(currentSessionProvider);
  if (session == null) return null;
  return ref.read(authRepositoryProvider).myAccount(session.token);
});
