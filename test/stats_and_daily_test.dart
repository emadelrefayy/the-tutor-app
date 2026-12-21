import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/features/daily/data/daily_store.dart';
import 'package:exam_night/features/stats/data/stats_store.dart';
import 'package:exam_night/features/stats/domain/student_stats.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late KeyValueStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await KeyValueStore.open();
  });

  test('a round moves last and best the way the old game did', () {
    var stats = const StudentStats();
    stats = stats.afterRound(answeredNow: 10, correctNow: 6, purse: 90);
    expect(stats.rounds, 1);
    expect(stats.answered, 10);
    expect(stats.correct, 6);
    expect(stats.last, 90);
    expect(stats.best, 90);
    expect(stats.accuracy, 60);

    // A worse round: last drops, best stays.
    stats = stats.afterRound(answeredNow: 10, correctNow: 3, purse: 45);
    expect(stats.rounds, 2);
    expect(stats.last, 45);
    expect(stats.best, 90);
    expect(stats.answered, 20);
  });

  test('the stats survive a restart of the app', () async {
    final stats = StatsStore(store);
    await stats.afterRound(answered: 5, correct: 4, purse: 60);

    final again = StatsStore(store).read();
    expect(again.rounds, 1);
    expect(again.last, 60);
    expect(again.best, 60);
  });

  test('the challenge keeps the best result and the play count for one day',
      () async {
    final daily = DailyStore(store);
    expect(daily.forDay('2026-12-21'), isNull);

    await daily.played('2026-12-21', 40);
    final afterOne = daily.forDay('2026-12-21')!;
    expect(afterOne.best, 40);
    expect(afterOne.plays, 1);

    await daily.played('2026-12-21', 25);
    final afterTwo = daily.forDay('2026-12-21')!;
    expect(afterTwo.best, 40, reason: 'the best stays the best');
    expect(afterTwo.plays, 2);

    // Another day starts empty.
    expect(daily.forDay('2026-12-22'), isNull);
  });

  test('the day key is the phone date', () {
    expect(dayKeyFor(DateTime(2026, 12, 21)), '2026-12-21');
    expect(dayKeyFor(DateTime(2026, 1, 5)), '2026-01-05');
  });
}
