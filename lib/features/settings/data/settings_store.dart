import '../../../core/storage/key_value_store.dart';

/// الإعدادات اللي بتتخزن على الموبايل: الصوت دلوقتي، وأي إعداد جديد بعد كده.
///
/// A tiny settings record. The old game kept `settings.sound` the same way, and
/// nothing here touches points or content.
class SettingsStore {
  SettingsStore(this._store);

  final KeyValueStore _store;

  static const String key = 'settings_v1';

  bool get soundOn => _store.readMap(key)?['sound'] as bool? ?? true;

  /// المواد اللي الطالب قفلها من الإعدادات: مابتدخلش في السلم ولا تحدي اليوم
  /// ولا الجولة السريعة، زي «المواد في الجولات» في اللعبة القديمة.
  Set<String> get lockedSubjects {
    final raw = _store.readMap(key)?['locked_subjects'];
    if (raw is! List) return {};
    return {
      for (final id in raw)
        if (id is String) id
    };
  }

  Future<void> setLocked(String subjectId, bool locked) async {
    final current = _store.readMap(key) ?? const <String, dynamic>{};
    final set = lockedSubjects;
    if (locked) {
      set.add(subjectId);
    } else {
      set.remove(subjectId);
    }
    await _store.writeMap(key, {...current, 'locked_subjects': set.toList()});
  }

  Future<void> setSound(bool on) async {
    final current = _store.readMap(key) ?? const <String, dynamic>{};
    await _store.writeMap(key, {...current, 'sound': on});
  }
}
