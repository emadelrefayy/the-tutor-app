import '../../../core/storage/key_value_store.dart';
import '../domain/student_stats.dart';

/// Round totals on the device, the way the old game's `stats` were kept.
class StatsStore {
  StatsStore(this._store);

  final KeyValueStore _store;

  static const String key = 'stats_v1';

  StudentStats read() => StudentStats.fromJson(_store.readMap(key) ?? const {});

  Future<StudentStats> afterRound({
    required int answered,
    required int correct,
    required int purse,
  }) async {
    final next = read().afterRound(
      answeredNow: answered,
      correctNow: correct,
      purse: purse,
    );
    await _store.writeMap(key, next.toJson());
    return next;
  }
}
