import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/core/sync/sync_queue.dart';
import 'package:exam_night/features/balance/data/balance_local_store.dart';
import 'package:exam_night/features/balance/data/balance_repository_impl.dart';
import 'package:exam_night/features/balance/domain/balance_remote.dart';
import 'package:exam_night/features/balance/domain/student_balance.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// سيرفر مزيف: بيرد برصيد ٥٠٠ للصف الرابع، وبيعدّ كل محاولة رفع.
class _FakeRemote implements BalanceRemote {
  _FakeRemote({this.serverBalance = 500, this.online = true});

  int serverBalance;
  bool online;
  int pushes = 0;

  @override
  Future<List<StudentBalance>> fetch(String token) async {
    if (!online) throw Exception('offline');
    return [
      StudentBalance(
        grade: 4,
        balance: serverBalance,
        updatedAt: DateTime.utc(2026, 12, 20),
      ),
    ];
  }

  @override
  Future<StudentBalance> push({
    required String token,
    required StudentBalance balance,
  }) async {
    pushes++;
    serverBalance = balance.balance;
    return balance.copyWith(dirty: false);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<BalanceRepositoryImpl> repoWith(_FakeRemote remote) async {
    SharedPreferences.setMockInitialValues({});
    final store = await KeyValueStore.open();
    return BalanceRepositoryImpl(
      local: BalanceLocalStore(store),
      remote: remote,
      queue: SyncQueue(store),
    );
  }

  test('جهاز فاضي: الرصيد بييجي من السيرفر ومفيش أي رفع', () async {
    final remote = _FakeRemote(serverBalance: 500);
    final repo = await repoWith(remote);

    // أول تشغيل: الطابور فاضي، فالمزامنة مش بترفع حاجة.
    await repo.sync('token');
    final settled = await repo.refresh(4, 'token');

    expect(settled!.balance, 500, reason: 'الرصيد اللي على السيرفر هو اللي ظهر');
    expect(remote.pushes, 0, reason: 'ممنوع يرفع صفر على جهاز جديد');
    expect((await repo.localBalance(4))!.balance, 500,
        reason: 'الرصيد اتحفظ محليًا بعد القراءة');
  });

  test('خصم على جهاز مالوش رصيد محلي: بيقرا السيرفر الأول', () async {
    final remote = _FakeRemote(serverBalance: 500);
    final repo = await repoWith(remote);
    await repo.refresh(4, 'token');

    final after = await repo.applyDelta(4, -5);

    expect(after.balance, 495, reason: '٥٠٠ ناقص ٥، مش ٠ ناقص ٥');
    expect(remote.pushes, 0, reason: 'الرفع بيحصل في المزامنة مش هنا');
  });

  test('لو السيرفر مش متاح وجهاز فاضي: بيرفض التعديل بدل ما يخمّن', () async {
    final remote = _FakeRemote(serverBalance: 500, online: false);
    final repo = await repoWith(remote);

    expect(() => repo.applyDelta(4, -5), throwsA(isA<StateError>()));
    expect(remote.pushes, 0);
  });
}
