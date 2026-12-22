import '../../../core/supabase/supabase_providers.dart';
import '../../../core/supabase/typed_client.dart';
import '../domain/balance_remote.dart';
import '../domain/student_balance.dart';

class BalanceRemoteDataSource implements BalanceRemote {
  BalanceRemoteDataSource(this._rpc);

  final TypedRpc _rpc;

  /// The server's copy of this student's balances, one row per grade.
  @override
  Future<List<StudentBalance>> fetch(String token) async {
    final rows = await guardServerCall(() => _rpc.call<List<dynamic>>(
          'student_balance',
          params: {'p_token': token},
          parse: (data) => (data as List?) ?? const [],
        ));
    return rows
        .whereType<Map>()
        .map((row) => StudentBalance.fromJson({
              ...row.cast<String, dynamic>(),
              'dirty': false,
            }))
        .toList();
  }

  /// Sends one grade's balance. The server keeps whichever write is newer and
  /// answers with the row that stands, so the device learns if it lost.
  @override
  Future<StudentBalance> push({
    required String token,
    required StudentBalance balance,
  }) async {
    final row = await guardServerCall(() => _rpc.call<Map<String, dynamic>>(
          'student_sync_balance',
          params: {
            'p_token': token,
            'p_grade': balance.grade,
            'p_balance': balance.balance,
            'p_client_updated_at': balance.updatedAt.toIso8601String(),
            'p_revision': balance.revision,
          },
          parse: (data) => (data as Map).cast<String, dynamic>(),
        ));
    return StudentBalance.fromJson({...row, 'dirty': false});
  }
}
