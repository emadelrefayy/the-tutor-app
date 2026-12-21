import '../../../core/supabase/supabase_providers.dart';
import '../../../core/supabase/typed_client.dart';
import '../domain/attempt_outcome.dart';

/// Sends one answer to `submit_attempt` and brings back what the server decided.
///
/// There is no local scoring on this path: the app sends the option that was
/// chosen, and the points come back from the server. That is what keeps a
/// leaderboard or a cup from ever being decided by a number this app made up.
class AttemptRemoteDataSource implements AttemptSubmitter {
  AttemptRemoteDataSource(this._rpc);

  final TypedRpc _rpc;

  @override
  Future<AttemptOutcome> submit({
    required String token,
    required String questionId,
    required int hintsUsed,
    int? chosenIndex,
    String? writtenAnswer,
  }) async {
    // Two doors on the server, one shape here: a written answer goes to
    // submit_written_attempt, a choice to submit_attempt. Both score through
    // the same body, so the two kinds cannot drift apart.
    final written = writtenAnswer != null;
    final data = await guardServerCall(() => _rpc.call<Map<String, dynamic>>(
          written ? 'submit_written_attempt' : 'submit_attempt',
          params: written
              ? {
                  'p_token': token,
                  'p_question_id': questionId,
                  'p_answer': writtenAnswer,
                  'p_hints_used': hintsUsed,
                }
              : {
                  'p_token': token,
                  'p_question_id': questionId,
                  'p_chosen_index': chosenIndex,
                  'p_hints_used': hintsUsed,
                },
          parse: (data) => (data as Map).cast<String, dynamic>(),
        ));
    return AttemptOutcome.fromJson(data);
  }
}
