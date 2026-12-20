import '../../../core/supabase/supabase_providers.dart';
import '../../../core/supabase/typed_client.dart';

class LeaderboardRemoteDataSource {
  LeaderboardRemoteDataSource(this._rpc);

  final TypedRpc _rpc;

  /// The ranking: this week's points, per grade and overall, in one call.
  ///
  /// This calls `weekly_board`, which adds up `attempts` the server scored.
  /// There used to be a second function ranking by the balance the phone sends;
  /// it is gone, because a ranking that trusts a number from a device is not a
  /// ranking.
  Future<List<Map<String, dynamic>>> fetch(String token) async {
    return guardServerCall(() => _rpc.call<List<Map<String, dynamic>>>(
          'weekly_board',
          params: {'p_token': token},
          parse: (data) => ((data as List?) ?? const [])
              .whereType<Map>()
              .map((row) => row.cast<String, dynamic>())
              .toList(),
        ));
  }
}
