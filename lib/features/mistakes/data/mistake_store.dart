import '../../../core/storage/key_value_store.dart';
import '../domain/mistake.dart';

/// The wrong answers on this phone, newest first.
///
/// Capped at [maxMistakes], like the old game: when a new one arrives and the
/// list is full, the oldest goes. A list that grows forever would slow the
/// phone down and help nobody.
class MistakeStore {
  MistakeStore(this._store);

  final KeyValueStore _store;

  static const String key = 'mistakes_v1';
  static const int maxMistakes = 80;

  List<Mistake> read() {
    final raw = _store.readMap(key);
    final rows = raw?['rows'];
    if (rows is! List) return const [];
    return [
      for (final row in rows)
        if (row is Map) Mistake.fromJson(row.cast<String, dynamic>()),
    ];
  }

  /// Adds one wrong answer. A question already on the list keeps its place at
  /// the front and its counter goes up, so the list stays a count of how often
  /// each one was missed.
  Future<List<Mistake>> add(Mistake mistake) async {
    final current = read();
    final without = current.where((m) => m.questionId != mistake.questionId);
    final existing = current.where((m) => m.questionId == mistake.questionId);
    final merged = [
      existing.isEmpty
          ? mistake
          : existing.first.again(mistake.lastWrongAt),
      ...without,
    ];
    final capped = merged.take(maxMistakes).toList();
    await _write(capped);
    return capped;
  }

  Future<void> clear() => _store.remove(key);

  Future<void> _write(List<Mistake> rows) => _store.writeMap(key, {
        'rows': [for (final row in rows) row.toJson()],
      });
}
