import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/student_balance.dart';

/// The student's balance for their grade, kept on the device.
///
/// The number on screen comes from the device, so it is right with no network.
/// A change is written locally first, then queued; the timer below drains the
/// queue whenever the network allows.
class BalanceController extends StateNotifier<StudentBalance?> {
  BalanceController(this._ref) : super(null) {
    _start();
    _timer = Timer.periodic(
      const Duration(seconds: 60),
      (_) => unawaited(syncNow()),
    );
    _ref.onDispose(() => _timer?.cancel());
  }

  final Ref _ref;
  Timer? _timer;

  Future<void> _start() async {
    final session = _ref.read(currentSessionProvider);
    if (session == null) return;
    final repository = _ref.read(balanceRepositoryProvider);
    final local = await repository.localBalance(session.grade);
    if (local != null && mounted) state = local;
    await syncNow();
  }

  /// Sends whatever is queued, then takes the server's number when it is newer.
  Future<void> syncNow() async {
    final session = _ref.read(currentSessionProvider);
    if (session == null) return;
    final repository = _ref.read(balanceRepositoryProvider);
    try {
      await repository.sync(session.token);
      final settled = await repository.refresh(session.grade, session.token);
      if (settled != null && mounted) state = settled;
    } catch (_) {
      // Offline: the local value stays, and the queue is untouched.
    }
  }

  Future<void> applyDelta(int delta) async {
    final session = _ref.read(currentSessionProvider);
    if (session == null) return;
    final repository = _ref.read(balanceRepositoryProvider);
    try {
      // الأول نتأكد إن فيه صف رصيد على الجهاز وتوكن. `applyDelta` بيرفض يعدّل
      // رقم مش معروف (عشان ما يمسحش رصيد حقيقي بصفر)، فمن غير السطر ده أول
      // إجابة بعد التنصيب كانت بتفشل بصمت والحصالة تفضل صفر (باج، ٢٦ ديسمبر).
      await repository.refresh(session.grade, session.token);
      final updated = await repository.applyDelta(session.grade, delta);
      if (mounted) state = updated;
    } catch (_) {
      // الشبكة قطعت: الجنيهات لسه على السيرفر في المحاولات، والرصيد هيتزامن
      // مع أول إجابة تنجح.
      return;
    }
    await syncNow();
  }

  /// Reads the server's number without pushing anything.
  Future<void> refreshFromServer() async {
    final session = _ref.read(currentSessionProvider);
    if (session == null) return;
    try {
      final settled = await _ref
          .read(balanceRepositoryProvider)
          .refresh(session.grade, session.token);
      if (settled != null && mounted) state = settled;
    } catch (_) {
      // Keep what is on screen.
    }
  }
}

final balanceControllerProvider =
    StateNotifierProvider<BalanceController, StudentBalance?>((ref) {
  return BalanceController(ref);
});

/// How many changes are still waiting to reach the server.
final pendingSyncCountProvider = FutureProvider<int>((ref) async {
  return ref.watch(syncQueueProvider).length();
});
