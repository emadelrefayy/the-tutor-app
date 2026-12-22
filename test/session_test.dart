import 'dart:math';

import 'package:exam_night/features/session/domain/session_code.dart';
import 'package:exam_night/features/session/domain/session_duration.dart';
import 'package:exam_night/features/session/domain/session_question_picker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('كود السيشن', () {
    test('٦ حروف كلهم من الأبجدية المسموحة', () {
      final code = SessionCode.generate(Random(1));
      expect(code.length, SessionCode.length);
      for (final letter in code.split('')) {
        expect(SessionCode.alphabet.contains(letter), isTrue,
            reason: 'الحرف $letter مش من الأبجدية');
      }
    });

    test('مفيش حروف بتتلخبط في السمع أو الكتابة', () {
      for (final bad in ['I', 'O', 'P', 'U', '0', '1']) {
        expect(SessionCode.alphabet.contains(bad), isFalse,
            reason: 'الحرف $bad لازم يبقى مش موجود');
      }
    });

    test('ألف كود مش فيهم تكرار', () {
      final random = Random(7);
      final codes = <String>{};
      for (var i = 0; i < 1000; i++) {
        codes.add(SessionCode.generate(random));
      }
      // ١١٣ مليون احتمال، فألف كود المفروض ميطلعوش تكرار.
      expect(codes.length, 1000);
    });

    test('التظبيط بيشيل المسافات والشرطات ويكبّر الحروف', () {
      expect(SessionCode.normalize(' ab-cd ef '), 'ABCDEF');
      expect(SessionCode.normalize('abcd-ef'), 'ABCDEF');
    });

    test('الكود الغلط بيترفض', () {
      expect(SessionCode.isValid('ABCDEF'), isTrue);
      expect(SessionCode.isValid('ABCDE'), isFalse, reason: '٥ حروف');
      expect(SessionCode.isValid('ABCDEFG'), isFalse, reason: '٧ حروف');
      expect(SessionCode.isValid('AB1DEF'), isFalse, reason: 'فيه رقم');
    });
  });

  group('مدة السيشن', () {
    test('كل خيار عدد أسئلة ليه مدة متفق عليها', () {
      expect(SessionDuration.secondsFor(10), 180);
      expect(SessionDuration.secondsFor(15), 240);
      expect(SessionDuration.secondsFor(20), 300);
      expect(SessionDuration.secondsFor(30), 480);
      expect(SessionDuration.secondsFor(40), 600);
      expect(SessionDuration.secondsFor(50), 720);
    });

    test('الخيارات المتاحة من ١٠ لـ ٥٠', () {
      expect(SessionDuration.questionChoices, [10, 15, 20, 30, 40, 50]);
    });

    test('أي عدد تاني بياخد ١٥ ثانية للسؤال بالتقريب لفوق', () {
      expect(SessionDuration.secondsFor(25), 420); // ٦.٢٥ دقيقة → ٧
      expect(SessionDuration.secondsFor(12), 180); // ٣ دقايق بالظبط
    });

    test('نص المدة بالعربي', () {
      expect(SessionDuration.labelFor(20), '5 دقايق');
      expect(SessionDuration.labelFor(50), '12 دقيقة');
    });
  });

  group('اختيار أسئلة السيشن', () {
    List<SessionCandidate> build(int lessons, int perLesson) {
      final list = <SessionCandidate>[];
      for (var lesson = 0; lesson < lessons; lesson++) {
        for (var i = 0; i < perLesson; i++) {
          list.add(SessionCandidate(
            id: 'L$lesson-Q$i',
            lessonKey: 'G4-SCI-T1-U1-L$lesson',
          ));
        }
      }
      return list;
    }

    test('بيرجّع العدد المطلوب بالظبط', () {
      final picked = pickSessionQuestions(
        candidates: build(10, 5),
        count: 20,
        random: Random(3),
      );
      expect(picked.length, 20);
      expect(picked.toSet().length, 20, reason: 'مفيش سؤال مكرر');
    });

    test('الأسئلة موزّعة على الدروس مش كلها من درس واحد', () {
      final picked = pickSessionQuestions(
        candidates: build(10, 5),
        count: 10,
        random: Random(4),
      );
      final lessons = picked.map((id) => id.split('-').first).toSet();
      expect(lessons.length, 10, reason: '١٠ أسئلة من ١٠ دروس');
    });

    test('لو الدروس أقل من العدد، بيكمّل من نفس الدروس', () {
      final picked = pickSessionQuestions(
        candidates: build(3, 4),
        count: 10,
        random: Random(5),
      );
      expect(picked.length, 10);
      expect(picked.toSet().length, 10);
    });

    test('لو الأسئلة أقل من المطلوب، بيرجّع اللي موجود', () {
      final picked = pickSessionQuestions(
        candidates: build(2, 2),
        count: 10,
        random: Random(6),
      );
      expect(picked.length, 4);
    });

    test('نفس البذرة بتدي نفس الاختيار (كل اللاعبين ياخدوا نفس المجموعة)', () {
      final first = pickSessionQuestions(
        candidates: build(6, 6),
        count: 15,
        random: Random(9),
      );
      final second = pickSessionQuestions(
        candidates: build(6, 6),
        count: 15,
        random: Random(9),
      );
      expect(first, second);
    });

    test('قائمة فاضية مش بتكسر', () {
      expect(
        pickSessionQuestions(candidates: const [], count: 10),
        isEmpty,
      );
    });
  });
}
