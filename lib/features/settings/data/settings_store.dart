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

  Future<void> setSound(bool on) async {
    final current = _store.readMap(key) ?? const <String, dynamic>{};
    await _store.writeMap(key, {...current, 'sound': on});
  }
}
