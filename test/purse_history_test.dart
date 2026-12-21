import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/features/balance/data/purse_history.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late PurseHistory history;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    history = PurseHistory(await KeyValueStore.open());
  });

  test('the best purse only goes up', () async {
    expect(history.best(), 0);
    expect(await history.note(120), isTrue);
    expect(history.best(), 120);
    expect(await history.note(80), isFalse);
    expect(history.best(), 120);
    expect(await history.note(300), isTrue);
    expect(history.best(), 300);
  });
}
