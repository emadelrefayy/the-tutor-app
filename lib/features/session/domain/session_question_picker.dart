/// اختيار أسئلة السيشن.
///
/// القاعدة المهمة: الأسئلة بتتختار **وقت إنشاء السيشن** وبتتخزن بالـids،
/// مش وقت اللعب. كده كل اللاعبين بيلعبوا نفس الأسئلة بنفس الترتيب،
/// ومفيش لاعب يشوف سؤال مختلف عن صاحبه.
///
/// والتوزيع بيكون على الدروس بالدور (round-robin): درس من هنا، درس من هنا،
/// لحد ما العدد يكمل — فمستحيل الـ١٠ أسئلة يطلعوا كلهم من درس واحد.
library;

import 'dart:math';

/// أقل حاجة محتاجينها من السؤال عشان نوزّعه: رقمه والدرس اللي جاي منه.
class SessionCandidate {
  const SessionCandidate({required this.id, required this.lessonKey});

  final String id;

  /// مفتاح الدرس (مثلاً «G4-SCI-T1-U2-L3»). الأسئلة اللي بنفس المفتاح بتتحسب
  /// من نفس الدرس، فبنوزّع عليهم بالتساوي.
  final String lessonKey;
}

/// بيرجّع ids الأسئلة المختارة، بترتيب اللعب النهائي.
///
/// الخطوات:
/// 1. نجمّع الأسئلة على دروس.
/// 2. نخلط كل درس من جوه، ونخلط ترتيب الدروس نفسها.
/// 3. نلف على الدروس بالدور وناخد سؤال من كل درس لحد ما العدد يكمل.
/// 4. لو الدروس خلصت والعدد لسه ناقص، نكمّل من الباقي.
/// 5. نخلط الترتيب النهائي.
List<String> pickSessionQuestions({
  required List<SessionCandidate> candidates,
  required int count,
  Random? random,
}) {
  if (count <= 0 || candidates.isEmpty) return const [];

  final rng = random ?? Random();
  final byLesson = <String, List<SessionCandidate>>{};
  for (final candidate in candidates) {
    byLesson.putIfAbsent(candidate.lessonKey, () => []).add(candidate);
  }

  final lessonKeys = byLesson.keys.toList()..shuffle(rng);
  for (final key in lessonKeys) {
    byLesson[key]!.shuffle(rng);
  }

  final picked = <String>[];
  var round = 0;
  var tookSomething = true;
  while (picked.length < count && tookSomething) {
    tookSomething = false;
    for (final key in lessonKeys) {
      if (picked.length >= count) break;
      final group = byLesson[key]!;
      if (round < group.length) {
        picked.add(group[round].id);
        tookSomething = true;
      }
    }
    round++;
  }

  picked.shuffle(rng);
  return picked;
}
