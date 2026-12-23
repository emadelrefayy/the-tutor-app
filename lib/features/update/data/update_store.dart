import '../../../core/storage/key_value_store.dart';
import '../domain/app_release.dart';

/// آخر إصدار عرفناه، وآخر مرة فحصنا. الاتنين بيتحفظوا على الموبايل.
///
/// الفايدة: الطالب يفتح اللعبة ١٠ مرات في اليوم، مش معقول كل مرة نكلم GitHub.
/// الكلام المحفوظ بيظهر على طول، والفحص الصامت بيحصل مرة كل ٢٤ ساعة.
class UpdateStore {
  UpdateStore(this._store);

  final KeyValueStore _store;

  static const String lastCheckKey = 'update.last_check_at';
  static const String latestKey = 'update.latest_release';

  /// آخر إصدار شفناه (حتى لو النت قطع بعد كده).
  AppRelease? get latest => AppRelease.fromMap(_store.readMap(latestKey));

  /// آخر مرة الفحص جاب رد من السيرفر.
  DateTime? get lastCheckAt {
    final raw = _store.readString(lastCheckKey);
    if (raw == null) return null;
    return DateTime.tryParse(raw);
  }

  Future<void> saveCheck(DateTime at, AppRelease? release) async {
    await _store.writeString(lastCheckKey, at.toUtc().toIso8601String());
    if (release == null) {
      await _store.remove(latestKey);
    } else {
      await _store.writeMap(latestKey, release.toMap());
    }
  }

  /// بيسجل إن الفحص حصل، من غير ما يغيّر آخر إصدار معروف.
  ///
  /// بيتنادى كمان لما الفحص يفشل (مفيش نت)، عشان ما نتحاولش مع كل فتحة
  /// للتطبيق — محاولة واحدة كل ٢٤ ساعة وكفاية.
  Future<void> markChecked(DateTime at) =>
      _store.writeString(lastCheckKey, at.toUtc().toIso8601String());

  /// هل حان وقت الفحص الصامت؟ (مرة كل [every]، والافتراضي ٢٤ ساعة)
  bool isCheckDue(DateTime now, {Duration every = const Duration(hours: 24)}) {
    final last = lastCheckAt;
    if (last == null) return true;
    return now.difference(last) >= every;
  }

  /// هل الكلام المحفوظ لسه طازة؟ (أقل من [fresh]، والافتراضي ٦ ساعات)
  ///
  /// طازة يعني نعرضه من غير ما نكلم الشبكة؛ أقدم من كده يعني بنعرضه كآخر
  /// معلومة معروفة، بس الفحص الجديد هو اللي يحكم.
  bool isCacheFresh(DateTime now, {Duration fresh = const Duration(hours: 6)}) {
    final last = lastCheckAt;
    if (last == null) return false;
    return now.difference(last) < fresh;
  }
}
