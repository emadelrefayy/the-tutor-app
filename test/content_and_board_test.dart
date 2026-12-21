import 'dart:convert';
import 'dart:io';

import 'package:exam_night/features/characters/domain/character.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/leaderboard/domain/leaderboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('leaderboard', () {
    test('one call fills six grade boards and the overall board', () {
      final rows = <Map<String, dynamic>>[
        {
          'scope': 'grade',
          'grade': 3,
          'rank': 1,
          'student_id': 'a',
          'display_name': 'نور',
          'points': 900,
        },
        {
          'scope': 'grade',
          'grade': 3,
          'rank': 2,
          'student_id': 'b',
          'display_name': 'سيف',
          'points': 400,
        },
        {
          'scope': 'overall',
          'grade': 5,
          'rank': 1,
          'student_id': 'c',
          'display_name': 'مريم',
          'points': 5000,
        },
        {
          'scope': 'overall',
          'grade': 3,
          'rank': 2,
          'student_id': 'a',
          'display_name': 'نور',
          'points': 900,
        },
      ];

      final board = Leaderboard.fromRows(rows);

      expect(board.grades, hasLength(6));
      expect(board.boardFor(3).entries, hasLength(2));
      expect(board.boardFor(1).entries, isEmpty);
      expect(board.overall, hasLength(2));
      // The overall board is a separate list, never mixed into a grade board.
      expect(board.boardFor(3).entries.first.displayName, 'نور');
      expect(board.overall.first.displayName, 'مريم');
    });
  });

  group('characters as data', () {
    test('art and animation slots are read from the data, per state', () {
      final character = Character.fromJson({
        'id': 'nour',
        'name': 'نور',
        'subject': 'english',
        'personality': 'بتحب الكلمات الجديدة.',
        'art': {
          'idle': 'assets/characters/nour_idle.png',
          'happy': 'assets/characters/nour_happy.png',
        },
        'animations': {'idle': 'assets/characters/nour_idle.json'},
      });

      // المسار القديم المسطّح (nour_idle.png) بيتحوّل لمكان واحد معروف:
      // فولدر باسم الشخصية، وجواه ملف باسم الحالة. كده لو السيرفر سمّى
      // الرسم بطريقة تانية، الرسم ما يضيعش.
      expect(character.artFor(CharacterMood.idle),
          'assets/characters/nour/idle.png');
      expect(character.artFor(CharacterMood.happy),
          'assets/characters/nour/happy.png');
      // No art named for a state falls back to idle instead of crashing.
      expect(character.artFor(CharacterMood.sad),
          'assets/characters/nour/idle.png');
      expect(character.animationFor(CharacterMood.idle), isNotNull);
      expect(character.animationFor(CharacterMood.sad), isNull);
    });
  });

  group('bundled content pack', () {
    test('parses, and every character has a named slot for every state', () {
      final raw = File('assets/content/content_pack.json').readAsStringSync();
      final pack = ContentPack.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );

      expect(pack.schemaVersion, 2);
      expect(pack.characters, isNotEmpty);
      expect(pack.subjects, isNotEmpty);
      expect(pack.questions, isNotEmpty);

      for (final character in pack.characters) {
        for (final mood in CharacterMood.values) {
          expect(
            character.artFor(mood),
            isNotEmpty,
            reason: '${character.id} has no slot for ${mood.key}',
          );
        }
      }
    });

    test('the approved characters are the ones in the pack', () {
      final raw = File('assets/content/content_pack.json').readAsStringSync();
      final pack = ContentPack.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );

      // سليم بالزي الأزهري اتضاف بقرار العميل (٢١ ديسمبر) لمادة التربية
      // الدينية: نفس الوش والرسم، لبس الأزهر. باقي المواد زي ما هي.
      expect(
        pack.characters.map((character) => character.id).toList(),
        ['roma', 'mouka', 'salim', 'yahya', 'salim_azhar'],
      );
    });

    test('each slot follows the path art drops into', () {
      // The contract is one folder per character and one file per mood:
      // assets/characters/<id>/<mood>.<ext>. Dropping a file at that path is the
      // whole of adding art, so the pattern is what the test pins down. Moka is
      // the only character with art so far; the rest still point at their slots
      // and the screen shows a named placeholder for a slot with no file.
      final raw = File('assets/content/content_pack.json').readAsStringSync();
      final pack = ContentPack.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );

      for (final character in pack.characters) {
        for (final mood in CharacterMood.values) {
          // فولدر واحد لكل شخصية، واسمه هو الـid بتاعها بالحرف، وجواه ملف
          // لكل حالة باسم الحالة. لو الاسم والفولدر اختلفوا (زي moka وmouka)
          // الاختبار ده هو اللي يمسكها قبل ما الرسم يضيع.
          expect(
            character.artFor(mood),
            matches(RegExp(
              '^assets/characters/${character.id}/${mood.key}\\.(png|jpg|webp)\$',
            )),
            reason: '${character.id} ${mood.key}',
          );
        }
      }

      // The files the pack names for mouka really ship.
      for (final mood in CharacterMood.values) {
        final path = pack.characters
            .firstWhere((character) => character.id == 'mouka')
            .artFor(mood);
        expect(File(path).existsSync(), isTrue, reason: path);
      }
    });

    test('the shipped seed is small, covers every grade, and leaves the rest '
        'to the server', () {
      final raw = File('assets/content/content_pack.json').readAsStringSync();
      final pack = ContentPack.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );

      // The APK carries a taste, not the bank: 21,449 questions live on the
      // server, and a seed that big would weigh the download down.
      expect(pack.questions.length, lessThan(400));
      expect(pack.questions.length, greaterThan(100));

      // Its version is below the live pack's, because the app downloads a new
      // pack only when the server's version is higher.
      expect(pack.version, lessThan(9));

      // Every grade can open a round on term one, and the grades whose term-two
      // banks exist can open one on term two as well.
      for (var grade = 1; grade <= 6; grade++) {
        expect(pack.playableFor(grade: grade, term: 1), isNotEmpty,
            reason: 'grade $grade must have something to play in term one');
      }
      for (final grade in [1, 4, 6]) {
        expect(pack.playableFor(grade: grade, term: 2), isNotEmpty,
            reason: 'grade $grade has a term-two bank');
      }

      // Both kinds of question are in the seed, so a first run can show both.
      expect(
        pack.questions.where((q) => q.kind == QuestionKind.written),
        isNotEmpty,
      );

      // Every question is answerable, in whichever way its kind asks.
      for (final question in pack.questions) {
        expect(question.prompt.trim(), isNotEmpty);
        if (question.kind == QuestionKind.written) {
          expect(question.options, isEmpty);
          expect(question.acceptedAnswers, isNotEmpty);
        } else {
          expect(question.options.length, greaterThanOrEqualTo(2));
          expect(question.correctIndex,
              inInclusiveRange(0, question.options.length - 1));
        }
      }
    });

    test('typing starts at grade two, and a round stays in one term', () {
      // A pack built here rather than read, so the rule is tested against a
      // shape and not against whichever questions happen to be in the seed.
      Question q(String id, int grade, int term, QuestionKind kind) => Question(
            id: id,
            subjectId: 'arabic',
            grade: grade,
            unit: '',
            lesson: 'درس',
            term: term,
            difficulty: 1,
            prompt: 'سؤال $id',
            options: kind == QuestionKind.choice ? const ['أ', 'ب'] : const [],
            correctIndex: 0,
            kind: kind,
            acceptedAnswers: kind == QuestionKind.written ? const ['جواب'] : const [],
          );

      final pack = ContentPack(
        version: 1,
        label: 'test',
        schemaVersion: 2,
        publishedAt: DateTime.utc(2026, 12, 20),
        subjects: const [],
        questions: [
          for (var grade = 1; grade <= 6; grade++) ...[
            q('c$grade-1', grade, 1, QuestionKind.choice),
            q('w$grade-1', grade, 1, QuestionKind.written),
          ],
          q('c1-2', 1, 2, QuestionKind.choice),
        ],
        characters: const [],
      );

      // Emad's rule: grade one is multiple choice only, and from grade two
      // upward a written question is allowed.
      expect(firstGradeWithWrittenQuestions, 2);
      expect(
        pack.playableFor(grade: 1, term: 1).every((x) => x.kind == QuestionKind.choice),
        isTrue,
      );
      for (var grade = 2; grade <= 6; grade++) {
        expect(
          pack.playableFor(grade: grade, term: 1)
              .any((x) => x.kind == QuestionKind.written),
          isTrue,
        );
      }

      // One round, one term, and only the terms that have content.
      expect(pack.termsFor(1), [1, 2]);
      expect(pack.termsFor(4), [1]);
      expect(pack.defaultTermFor(4), 1);
      expect(
        pack.playableFor(grade: 1, term: 2).every((x) => x.term == 2),
        isTrue,
      );
    });

    test('a written question that could be marked wrong while right never '
        'reaches a round', () {
      Question written(String id, List<String> accepted) => Question(
            id: id,
            subjectId: 'social_studies',
            grade: 4,
            unit: '',
            lesson: 'درس',
            term: 2,
            difficulty: 1,
            prompt: 'سؤال',
            options: const [],
            correctIndex: 0,
            kind: QuestionKind.written,
            acceptedAnswers: accepted,
          );

      // A short answer whose plain spelling the server accepts as it stands.
      final safe = written('safe', const ['كتاب', 'كتاب']);
      final unsafe = written('unsafe', const ['الحرانية التي في الجيزة عند النهر']);
      final pack = ContentPack(
        version: 1,
        label: 'test',
        schemaVersion: 2,
        publishedAt: DateTime.utc(2026, 12, 20),
        subjects: const [],
        questions: [safe, unsafe],
        characters: const [],
      );

      final playable = pack.playableFor(grade: 4, term: 2).map((q) => q.id).toList();
      expect(playable, contains('safe'));
      expect(playable, isNot(contains('unsafe')));
    });
  });
}
