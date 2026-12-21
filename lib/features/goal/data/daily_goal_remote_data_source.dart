import '../../../core/supabase/supabase_providers.dart';
import '../../../core/supabase/typed_client.dart';
import '../domain/daily_goal.dart';

/// Reads today's points from the server. There is no other source for them.
class DailyGoalRemoteDataSource {
  DailyGoalRemoteDataSource(this._rpc);

  final TypedRpc _rpc;

  Future<DailyGoal?> fetch(String token) async {
    final data = await guardServerCall(() => _rpc.call<Object?>(
          'student_day',
          params: {'p_token': token},
          parse: (data) => data,
        ));
    if (data is! Map) return null;
    return DailyGoal.fromJson(data.cast<String, dynamic>());
  }
}
