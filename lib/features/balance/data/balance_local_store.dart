import '../../../core/storage/key_value_store.dart';
import '../domain/student_balance.dart';

class BalanceLocalStore {
  BalanceLocalStore(this._store);

  static const String _key = 'balances.v1';

  final KeyValueStore _store;

  Future<StudentBalance?> read(int grade) async {
    final json = _store.readMap(_key);
    final grades = json?['grades'];
    if (grades is! Map) return null;
    final raw = grades['$grade'];
    if (raw is! Map) return null;
    try {
      return StudentBalance.fromJson(raw.cast<String, dynamic>());
    } catch (_) {
      return null;
    }
  }

  Future<List<StudentBalance>> readAll() async {
    final json = _store.readMap(_key);
    final grades = json?['grades'];
    if (grades is! Map) return [];
    final result = <StudentBalance>[];
    for (final raw in grades.values) {
      if (raw is Map) {
        try {
          result.add(StudentBalance.fromJson(raw.cast<String, dynamic>()));
        } catch (_) {
          // A corrupt entry is skipped, not fatal: the server value wins on the
          // next refresh.
        }
      }
    }
    return result;
  }

  Future<void> write(StudentBalance balance) async {
    final json = _store.readMap(_key) ?? {'grades': <String, dynamic>{}};
    final grades = (json['grades'] as Map?)?.cast<String, dynamic>() ?? {};
    grades['${balance.grade}'] = balance.toJson();
    await _store.writeMap(_key, {'grades': grades});
  }
}
