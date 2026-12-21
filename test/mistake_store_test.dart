import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/features/mistakes/data/mistake_store.dart';
import 'package:exam_night/features/mistakes/domain/mistake.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Mistake _wrong(String id, {String subject = 'arabic', int times = 1}) => Mistake(
      questionId: id,
      subjectId: subject,
      grade: 4,
      times: times,
      lastWrongAt: DateTime.utc(2026, 12, 21),
    );

void main() {
  late MistakeStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = MistakeStore(await KeyValueStore.open());
  });

  test('a wrong answer is kept, newest first', () async {
    await store.add(_wrong('q1'));
    await store.add(_wrong('q2'));

    final rows = store.read();
    expect(rows.map((m) => m.questionId), ['q2', 'q1']);
  });

  test('the same question wrong again counts, and moves to the front', () async {
    await store.add(_wrong('q1'));
    await store.add(_wrong('q2'));
    await store.add(_wrong('q1'));

    final rows = store.read();
    expect(rows.first.questionId, 'q1');
    expect(rows.first.times, 2);
    expect(rows.length, 2, reason: 'no duplicate rows');
  });

  test('eighty is the cap, and the oldest goes first', () async {
    for (var i = 0; i < 85; i++) {
      await store.add(_wrong('q$i'));
    }

    final rows = store.read();
    expect(rows.length, MistakeStore.maxMistakes);
    expect(rows.first.questionId, 'q84');
    expect(rows.any((m) => m.questionId == 'q0'), isFalse,
        reason: 'the oldest dropped off');
  });

  test('clearing empties the list', () async {
    await store.add(_wrong('q1'));
    await store.clear();
    expect(store.read(), isEmpty);
  });
}
