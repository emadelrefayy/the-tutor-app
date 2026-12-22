import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/features/plan/data/study_plan_store.dart';
import 'package:exam_night/features/plan/domain/study_plan.dart';
import 'package:exam_night/features/plan/presentation/study_plan_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<StudyPlanController> controller() async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    return StudyPlanController(StudyPlanStore(kv));
  }

  test('الجدول بيبدأ فاضي وبيتحفظ على الجهاز', () async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    final c = StudyPlanController(StudyPlanStore(kv));
    expect(c.state, isEmpty);

    await c.add(subject: StudySubject.math, days: [0], startMinutes: 16 * 60);
    expect(c.state.length, 1);

    // كونترولر جديد على نفس التخزين = التطبيق اتقفل واتفتح.
    final again = StudyPlanController(StudyPlanStore(kv));
    expect(again.state.length, 1);
    expect(again.state.first.subject, StudySubject.math);
    expect(again.state.first.startMinutes, 16 * 60);
  });

  test('«كل يوم» = السبت للخميس، ومفيش تكرار في نفس الوقت', () async {
    final c = await controller();
    await c.add(
      subject: StudySubject.arabic,
      days: const [0, 1, 2, 3, 4, 5],
      startMinutes: 17 * 60,
    );
    expect(c.state.length, 6);
    expect(c.state.any((s) => s.day == 6), isFalse); // الجمعة إجازة

    // نفس اليوم ونفس الوقت تاني: ميتضافش.
    await c.add(
      subject: StudySubject.science,
      days: const [0],
      startMinutes: 17 * 60,
    );
    expect(c.state.length, 6);
  });

  test('الحصة اللي جاية النهاردة', () async {
    final c = await controller();
    await c.add(subject: StudySubject.math, days: [0], startMinutes: 16 * 60);
    await c.add(subject: StudySubject.arabic, days: [0], startMinutes: 18 * 60);

    // ساعة ٥ العصر: الحصة اللي جاية عربي ٦.
    final five = nextSessionToday(c.state, DateTime(2026, 12, 26, 17));
    expect(five?.subject, StudySubject.arabic);

    // ساعة ٤ ونص: الحصة اللي جاية عربي ٦ كمان (مش math اللي فاتت).
    final half = nextSessionToday(c.state, DateTime(2026, 12, 26, 16, 45));
    expect(half?.subject, StudySubject.arabic);

    // يوم تاني مفيش حصص.
    expect(nextSessionToday(c.state, DateTime(2026, 12, 27, 17)), isNull);
  });

  test('المسح بيرجع الجدول فاضي وبيتحفظ', () async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    final c = StudyPlanController(StudyPlanStore(kv));
    await c.add(subject: StudySubject.english, days: [2], startMinutes: 900);
    final id = c.state.first.id;
    await c.remove(id);
    expect(c.state, isEmpty);
    expect(StudyPlanController(StudyPlanStore(kv)).state, isEmpty);
  });

  test('وقت الحصة بيتكتب بالعربي الصح', () {
    expect(studyTimeText(16 * 60), '4:00 م');
    expect(studyTimeText(9 * 60 + 30), '9:30 ص');
    expect(studyTimeText(12 * 60), '12:00 م');
    expect(studyTimeText(0), '12:00 ص');
  });
}
