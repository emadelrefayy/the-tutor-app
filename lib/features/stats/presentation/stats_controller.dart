import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../domain/student_stats.dart';

/// The round totals, held in memory so a screen that shows them updates the
/// moment a round ends.
///
/// It starts from what the phone kept, and writes through to the same store, so
/// the numbers survive closing the app.
class StatsController extends StateNotifier<StudentStats> {
  StatsController(this._ref) : super(_ref.read(statsStoreProvider).read());

  final Ref _ref;

  Future<void> afterRound({
    required int answered,
    required int correct,
    required int purse,
  }) async {
    state = await _ref.read(statsStoreProvider).afterRound(
          answered: answered,
          correct: correct,
          purse: purse,
        );
  }
}

final statsControllerProvider =
    StateNotifierProvider<StatsController, StudentStats>((ref) {
  return StatsController(ref);
});
