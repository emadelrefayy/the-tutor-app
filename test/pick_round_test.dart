// الجولة لازم تختار أسئلة مختلفة كل مرة، مش أول عشر أسئلة في الباكدج.
import 'dart:math';

import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/play/presentation/play_controller.dart';
import 'package:flutter_test/flutter_test.dart';

Question _q(int i) => Question(
      id: 'q$i',
      subjectId: 'islamic_religion',
      grade: 5,
      unit: '',
      lesson: '',
      term: 1,
      difficulty: 1,
      prompt: 'p$i',
      options: const ['a', 'b'],
      correctIndex: 0,
    );

void main() {
  final pool = [for (var i = 0; i < 85; i++) _q(i)];

  test('الاختيار بياخد عدد الجولة من البنك', () {
    final picked = pickRound(pool, 10, Random(7));
    expect(picked.length, 10);
    expect(picked.every(pool.contains), isTrue);
  });

  test('جولتين مختلفتين مش بيطلعوا نفس الأسئلة', () {
    final a = pickRound(pool, 10, Random(1)).map((q) => q.id).toList();
    final b = pickRound(pool, 10, Random(2)).map((q) => q.id).toList();
    expect(a, isNot(equals(b)));
  });

  test('البنك الأصلي مش بيتغيّر', () {
    pickRound(pool, 10, Random(3));
    expect(pool.map((q) => q.id).take(3), ['q0', 'q1', 'q2']);
  });

  test('جلسة ورا جلسة مفيش سؤال مشترك', () {
    final first = pickRound(pool, 10, Random(11));
    final avoid = first.map((q) => q.id).toSet();
    final second = pickRound(pool, 10, Random(12), avoid: avoid);
    expect(second.map((q) => q.id).toSet().intersection(avoid), isEmpty);
  });

  test('بنك أصغر من الجولة بيرجع كله', () {
    final small = pool.take(4).toList();
    expect(pickRound(small, 10, Random(4)).length, 4);
  });
}
