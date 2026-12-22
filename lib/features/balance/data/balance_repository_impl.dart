import '../../../core/sync/sync_operation.dart';
import '../../../core/sync/sync_processor.dart';
import '../../../core/sync/sync_queue.dart';
import '../domain/balance_repository.dart';
import '../domain/student_balance.dart';
import 'balance_local_store.dart';
import '../domain/balance_remote.dart';

class BalanceRepositoryImpl implements BalanceRepository {
  BalanceRepositoryImpl({
    required this.local,
    required this.remote,
    required this.queue,
  }) {
    processor = SyncProcessor(
      queue: queue,
      handlers: {balanceOperation: _pushOne},
    );
  }

  /// Queue type for "set this grade's balance to this value".
  static const String balanceOperation = 'balance.set';

  final BalanceLocalStore local;
  final BalanceRemote remote;
  final SyncQueue queue;

  late final SyncProcessor processor;

  String? _token;

  @override
  Future<StudentBalance?> localBalance(int grade) => local.read(grade);

  @override
  Future<StudentBalance> applyDelta(int grade, int delta) async {
    var existing = await local.read(grade);
    if (existing == null) {
      // قاعدة الأمان: ممنوع نحسب رصيد من الصفر.
      // جهاز جديد مالوش رصيد محلي لازم يقرا السيرفر الأول، وإلا أول خصم
      // هيرفع رقم مبني على صفر ويمسح رصيد الطالب الحقيقي.
      final token = _token;
      if (token != null) existing = await refresh(grade, token);
      if (existing == null) {
        throw StateError(
          'الرصيد مش معروف على الجهاز ومش قادر أقراه من السيرفر، '
          'فمش هعدّل فيه.',
        );
      }
    }
    final current = existing;
    final updated = current.changeBy(delta);
    await local.write(updated);
    await queue.add(
      type: balanceOperation,
      payload: {
        'grade': updated.grade,
        'balance': updated.balance,
        'updated_at': updated.updatedAt.toIso8601String(),
        'revision': updated.revision,
      },
    );
    return updated;
  }

  @override
  Future<StudentBalance?> refresh(int grade, String token) async {
    _token = token;
    final remoteBalances = await remote.fetch(token);
    StudentBalance? server;
    for (final candidate in remoteBalances) {
      if (candidate.grade == grade) server = candidate;
    }
    final mine = await local.read(grade);
    if (server == null) return mine;
    if (mine == null) {
      await local.write(server);
      return server;
    }
    // Last write wins. A local change made while offline is later than the
    // server row, so it survives and is pushed on the next sync.
    final settled = mine.resolveAgainst(server);
    await local.write(settled);
    return settled;
  }

  @override
  Future<void> sync(String token) async {
    _token = token;
    await processor.drain();
  }

  Future<bool> _pushOne(SyncOperation operation) async {
    final token = _token;
    if (token == null) return false;
    final payload = operation.payload;
    final balance = StudentBalance(
      grade: (payload['grade'] as num).toInt(),
      balance: (payload['balance'] as num).toInt(),
      updatedAt: DateTime.parse(payload['updated_at'] as String),
      revision: (payload['revision'] as num?)?.toInt() ?? 0,
      dirty: true,
    );
    final settled = await remote.push(token: token, balance: balance);
    // The server's answer after a write is what stands: it applied the newer
    // of the two, so this row is the truth even when it is not the number the
    // device sent.
    await local.write(settled);
    return true;
  }
}
