import '../../../core/storage/key_value_store.dart';

/// The highest purse this phone has seen.
///
/// The old game showed "أفضل حصالة" on the result card. It is a memory on the
/// device, never a score: the server's balance is still the only money.
class PurseHistory {
  PurseHistory(this._store);

  final KeyValueStore _store;

  static const String key = 'best_purse_v1';

  int best() => int.tryParse(_store.readString(key) ?? '') ?? 0;

  /// Records a purse, and says whether it beat the best one.
  Future<bool> note(int purse) async {
    if (purse <= best()) return false;
    await _store.writeString(key, '$purse');
    return true;
  }
}
