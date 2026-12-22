import '../../../core/storage/key_value_store.dart';
import '../domain/study_plan.dart';

/// مكان حفظ الجدول على الجهاز.
///
/// التخزين في SharedPreferences جنب باقي الحاجات الصغيرة (الجلسة والرصيد)،
/// فمحتاجينش نت ولاعملية على السيرفر عشان الجدول يشتغل.
const String studyPlanKey = 'study_plan_v1';

class StudyPlanStore {
  StudyPlanStore(this._store);

  final KeyValueStore _store;

  List<StudySession> read() {
    final raw = _store.readMap(studyPlanKey);
    if (raw == null) return const [];
    final list = raw['sessions'];
    if (list is! List) return const [];
    final out = <StudySession>[];
    for (final item in list) {
      if (item is Map) {
        final parsed = StudySession.fromJson(item.cast<String, dynamic>());
        if (parsed != null) out.add(parsed);
      }
    }
    out.sort((a, b) {
      final byDay = a.day.compareTo(b.day);
      return byDay != 0 ? byDay : a.startMinutes.compareTo(b.startMinutes);
    });
    return out;
  }

  Future<void> write(List<StudySession> sessions) {
    return _store.writeMap(studyPlanKey, {
      'sessions': sessions.map((s) => s.toJson()).toList(),
    });
  }
}
