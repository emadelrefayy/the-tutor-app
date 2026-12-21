import '../../../core/supabase/supabase_providers.dart';
import '../../../core/supabase/typed_client.dart';

/// The ladder's two server calls.
///
/// `start_ladder` opens a run and hands back the rules, so the app never keeps
/// its own copy of "eleven levels, 500, two hints". `ladder_top` is the only
/// call that can pay: the server re-checks all eleven answers itself, and a run
/// that did not reach the top is never sent at all.
class LadderRemoteDataSource {
  LadderRemoteDataSource(this._rpc);

  final TypedRpc _rpc;

  Future<LadderRules?> start(String token) async {
    final data = await guardServerCall(() => _rpc.call<Object?>(
          'start_ladder',
          params: {'p_token': token},
          parse: (data) => data,
        ));
    if (data is! Map) return null;
    return LadderRules.fromJson(data.cast<String, dynamic>());
  }

  /// Sends the eleven answers in one go. Returns what the server decided.
  Future<LadderResult?> top({
    required String token,
    required String runId,
    required List<Map<String, dynamic>> answers,
  }) async {
    final data = await guardServerCall(() => _rpc.call<Object?>(
          'ladder_top',
          params: {
            'p_token': token,
            'p_run': runId,
            'p_answers': answers,
          },
          parse: (data) => data,
        ));
    if (data is! Map) return null;
    return LadderResult.fromJson(data.cast<String, dynamic>());
  }
}

/// What the server says a ladder is.
class LadderRules {
  const LadderRules({
    required this.runId,
    required this.levelCount,
    required this.total,
    required this.hints,
    required this.difficulties,
  });

  final String runId;
  final int levelCount;
  final int total;
  final int hints;

  /// The difficulty each level asks for, in order.
  final List<int> difficulties;

  factory LadderRules.fromJson(Map<String, dynamic> json) {
    int number(Object? value) => value is num ? value.toInt() : 0;
    final raw = json['difficulties'];
    return LadderRules(
      runId: json['ladder_run_id'] as String? ?? '',
      levelCount: number(json['level_count']),
      total: number(json['total']),
      hints: number(json['hints']),
      difficulties: raw is List
          ? raw.map((value) => number(value)).toList()
          : const <int>[],
    );
  }
}

/// What the server decided at the top.
class LadderResult {
  const LadderResult({
    required this.topped,
    required this.points,
    required this.bonus,
    required this.total,
  });

  final bool topped;
  final int points;
  final int bonus;
  final int total;

  factory LadderResult.fromJson(Map<String, dynamic> json) {
    int number(Object? value) => value is num ? value.toInt() : 0;
    return LadderResult(
      topped: json['topped'] == true,
      points: number(json['points']),
      bonus: number(json['bonus']),
      total: number(json['total']),
    );
  }
}
