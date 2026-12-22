import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../data/study_plan_store.dart';
import '../domain/study_plan.dart';

/// الجدول اللي الطالب عمله، محفوظ على الجهاز.
///
/// كل تعديل بيتكتب على الجهاز فورًا، فلو قفل التطبيق وفتحه تاني (أو كان
/// أوفلاين) الجدول زي ما هو.
class StudyPlanController extends StateNotifier<List<StudySession>> {
  StudyPlanController(this._store) : super(_store.read());

  final StudyPlanStore _store;

  Future<void> add({
    required StudySubject subject,
    required List<int> days,
    required int startMinutes,
    int durationMinutes = 30,
  }) async {
    final next = [...state];
    for (final day in days) {
      final clash = next.any(
        (s) => s.day == day && s.startMinutes == startMinutes,
      );
      if (clash) continue;
      next.add(StudySession(
        id: 'p${DateTime.now().microsecondsSinceEpoch}-$day',
        subject: subject,
        day: day,
        startMinutes: startMinutes,
        durationMinutes: durationMinutes,
      ));
    }
    next.sort((a, b) {
      final byDay = a.day.compareTo(b.day);
      return byDay != 0 ? byDay : a.startMinutes.compareTo(b.startMinutes);
    });
    state = next;
    await _store.write(next);
  }

  Future<void> remove(String id) async {
    final next = state.where((s) => s.id != id).toList();
    state = next;
    await _store.write(next);
  }

  Future<void> clear() async {
    state = const [];
    await _store.write(const []);
  }
}

final studyPlanProvider =
    StateNotifierProvider<StudyPlanController, List<StudySession>>(
  (ref) =>
      StudyPlanController(StudyPlanStore(ref.watch(keyValueStoreProvider))),
);

/// حصص يوم معيّن مرتّبة بالوقت.
List<StudySession> sessionsOfDay(List<StudySession> all, int day) =>
    all.where((s) => s.day == day).toList()
      ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));

/// الحصة اللي جاية النهاردة (أو أول حصة النهاردة لو لسه بدري).
StudySession? nextSessionToday(List<StudySession> all, DateTime now) {
  final today = sessionsOfDay(all, studyDayIndex(now));
  if (today.isEmpty) return null;
  final minutes = now.hour * 60 + now.minute;
  for (final s in today) {
    if (s.endMinutes > minutes) return s;
  }
  return today.first;
}
