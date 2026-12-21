import '../../../core/storage/key_value_store.dart';
import '../domain/daily_record.dart';

/// The challenge's record per day, on the device.
///
/// A memory, not a score: the points themselves are the server's. The old game
/// kept the same two numbers in local storage and reset them by the device's
/// day key, which is what this does.
class DailyStore {
  DailyStore(this._store);

  final KeyValueStore _store;

  static const String key = 'daily_challenge_v1';

  /// Days kept. A year of play would still be a small map, but old days are
  /// only there to be read; keeping thirty is plenty.
  static const int keepDays = 30;

  Map<String, DailyRecord> _all() {
    final raw = _store.readMap(key) ?? const {};
    final rows = raw['days'];
    if (rows is! Map) return {};
    return {
      for (final entry in rows.entries)
        if (entry.value is Map)
          '${entry.key}': DailyRecord.fromJson(
            '${entry.key}',
            (entry.value as Map).cast<String, dynamic>(),
          ),
    };
  }

  DailyRecord? forDay(String day) => _all()[day];

  /// Records one finished challenge and returns the day's new record.
  Future<DailyRecord> played(String day, int points) async {
    final all = _all();
    final record =
        (all[day] ?? DailyRecord(day: day, best: 0, plays: 0)).played(points);
    all[day] = record;
    final days = all.keys.toList()..sort();
    final kept =
        days.length > keepDays ? days.sublist(days.length - keepDays) : days;
    await _store.writeMap(key, {
      'days': {for (final d in kept) d: all[d]!.toJson()},
    });
    return record;
  }
}

/// The day key the challenge is kept under: the device's own date.
///
/// The server has its own game day for points; this is only the label on the
/// challenge card, so the phone's date is the right one to use.
String dayKeyFor(DateTime now) {
  final month = now.month.toString().padLeft(2, '0');
  final day = now.day.toString().padLeft(2, '0');
  return '${now.year}-$month-$day';
}
