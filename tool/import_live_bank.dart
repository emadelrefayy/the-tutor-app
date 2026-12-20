// Importer: the term-one bank that lives inside the live game build, together
// with the term-two bank files, into ONE content pack that carries both terms.
//
// Why one pack: the game shows a term switch, and a term with no rows would
// open an empty round. Both terms travel in the same pack, so a phone that has
// the pack has both.
//
// The term-one bank is not a JSON file. It sits inside the shipped build as two
// globals:
//
//   window.SUBJECTS = ["اللغة العربية", ...]
//   window.GRADES   = [{ "g": 1, "lessons": [...], "questions": [...],
//                        "ar": { "3": [...] } }, ...]
//   window.DISABLED_QUESTIONS = [ ...items the game itself hides... ]
//
// Each question is a tuple, not an object:
//
//   [ id, subjectIndex, type, prompt, difficulty,
//     choices|null, answerText, acceptedAnswers|null, explanation, lessonIndex,
//     (sometimes) a short slug ]
//
// Three types exist in the source: `mcq`, `tf` and `fb`.
//
//   mcq -> choices + the answer text; the index is where the text sits.
//   tf  -> answer text is صح or خطأ; the two choices are made here.
//   fb  -> fill in the blank: answered by typing. It goes in as a written
//          question (kind 'written'), keeping its answer and every accepted
//          spelling that came with it. It is never turned into a multiple
//          choice question, because that would be a different question.
//
// Term one has no unit field. The lesson name goes into `lesson` and `unit`
// stays empty: a lesson is not renamed into a unit just to fill a column.
//
// Run it from the project root:
//
//   dart run tool/import_live_bank.dart /downloads/laylat-alimtihan-1.39-2e555ffd.html
//   dart run tool/import_live_bank.dart <same file> --write
//
// Without --write it only reads and reports: nothing on disk changes. With
// --write it writes exactly two files:
//
//   assets/content/content_pack.json                                    the pack the app ships with
//   supabase/migrations/20261219000800_content_pack_4_both_terms.sql     the same pack, on the server
//
// It refuses to write anything if an item is malformed or a field is one it
// does not understand, because a bank that is half imported is worse than a
// bank that failed loudly.

import 'dart:convert';
import 'dart:io';

/// The pack identity. Version 4 is the first pack that holds both terms, so a
/// phone on version 3 downloads it the next time it opens.
const int packVersion = 4;
const int schemaVersion = 2;
const String packLabel = 'بنك الأسئلة — الترم الأول والثاني';
const String publishedAt = '2026-12-19T00:00:00Z';

const int termOne = 1;
const int termTwo = 2;

/// Where the two outputs go, relative to the project root.
const String assetPath = 'assets/content/content_pack.json';
const String migrationPath =
    'supabase/migrations/20261219000800_content_pack_4_both_terms.sql';

/// The subjects the app knows, with the short Arabic name it shows.
///
/// `ict` is new here: grades four to six carry a technology subject in the live
/// bank, and the pack cannot hold a question whose subject does not exist.
const List<Map<String, String>> knownSubjects = [
  {'id': 'arabic', 'name': 'عربي', 'character_id': ''},
  {'id': 'islamic_religion', 'name': 'تربية دينية', 'character_id': ''},
  {'id': 'math', 'name': 'رياضيات', 'character_id': ''},
  {'id': 'english', 'name': 'إنجليزي', 'character_id': ''},
  {'id': 'science', 'name': 'علوم', 'character_id': ''},
  {'id': 'social_studies', 'name': 'دراسات', 'character_id': ''},
  {'id': 'ict', 'name': 'تكنولوجيا المعلومات', 'character_id': ''},
  {'id': 'art', 'name': 'رسم', 'character_id': ''},
];

/// The subject names as the live build writes them, mapped to the id above.
/// A name that is not here stops the import: a new subject is a product
/// decision, not something to invent while importing.
const Map<String, String> liveSubjectNames = {
  'اللغة العربية': 'arabic',
  'التربية الدينية الإسلامية': 'islamic_religion',
  'الدراسات الاجتماعية': 'social_studies',
  'Math': 'math',
  'Science': 'science',
  'English': 'english',
  'تكنولوجيا المعلومات والاتصالات': 'ict',
};

/// The term-two banks, one file per subject, by stable name prefix.
const Map<String, String> termTwoBanks = {
  'arabic': 'arabic_g1_term2-*.json',
  'islamic_religion': 'islamic_religion_g1_term2-*.json',
  'math': 'math_g1_term2-*.json',
  'english': 'english_g1_term2-*.json',
};

void main(List<String> args) {
  final options = args.where((a) => a.startsWith('--')).toSet();
  final paths = args.where((a) => !a.startsWith('--')).toList();
  final write = options.contains('--write');
  final includeAr = options.contains('--include-ar');
  for (final unknown in options) {
    if (unknown != '--write' && unknown != '--include-ar') {
      fail('unknown option $unknown (I know --write and --include-ar)');
    }
  }
  if (paths.isEmpty) {
    fail('give me the live build, e.g. /downloads/laylat-alimtihan-1.39.html');
  }

  final build = File(paths.first);
  if (!build.existsSync()) fail('build not found: ${build.path}');
  final html = build.readAsStringSync();

  final subjectNames = (jsonDecode(_global(html, 'window.SUBJECTS')) as List)
      .map((s) => s as String)
      .toList();
  final grades = jsonDecode(_global(html, 'window.GRADES')) as List;
  final disabled = _disabledIds(html);

  final questions = <Map<String, dynamic>>[];
  final seenIds = <String>{};

  // Counting what happened, so the dry run can be honest about it.
  final byTerm = <int, int>{};
  final byTermSubject = <String, int>{};
  final byTermType = <String, int>{};
  final byGrade = <int, int>{};
  final lessonNames = <String>{};
  var skippedDisabled = 0;
  var writtenKept = 0;
  var slugFieldSeen = 0;
  var arItemsSeen = 0;

  for (final rawGrade in grades) {
    final grade = (rawGrade as Map).cast<String, dynamic>();
    final g = grade['g'] as int;
    final lessons = (grade['lessons'] as List).map((l) => l as String).toList();

    // The main bank of the grade, then (optionally) the extra `ar` bank.
    final banks = <List<dynamic>>[grade['questions'] as List];
    final ar = (grade['ar'] as Map?) ?? const {};
    for (final entry in ar.entries) {
      arItemsSeen += (entry.value as List).length;
      if (includeAr) banks.add(entry.value as List);
    }

    for (final bank in banks) {
      for (final rawItem in bank) {
        final item = rawItem as List;

        // Ten fields is the shape I know. An eleventh has only ever been a
        // short slug string; anything else is a shape I do not understand.
        if (item.length != 10 && item.length != 11) {
          fail('${item.isEmpty ? 'an item' : item[0]}: ${item.length} fields, '
              'I understand 10 or 11');
        }
        if (item.length == 11 && item[10] is! String) {
          fail('${item[0]}: the eleventh field is ${item[10].runtimeType}, '
              'I only understand a text slug there');
        }
        if (item.length == 11) slugFieldSeen++;

        final id = item[0] as String;
        if (!seenIds.add(id)) fail('duplicate question id: $id');

        final subjectIndex = item[1] as int;
        if (subjectIndex < 0 || subjectIndex >= subjectNames.length) {
          fail('$id: subject index $subjectIndex is outside the subject list');
        }
        final subjectName = subjectNames[subjectIndex];
        final subjectId = liveSubjectNames[subjectName];
        if (subjectId == null) {
          fail('$id: subject "$subjectName" is not one I know. '
              'Add it to liveSubjectNames and knownSubjects.');
        }

        final type = item[2] as String;
        final prompt = (item[3] as String).trim();
        if (prompt.isEmpty) fail('$id: empty question');
        final difficulty = item[4] as int;
        if (difficulty < 1 || difficulty > 3) {
          fail('$id: difficulty $difficulty is not 1, 2 or 3');
        }
        final explanation = (item[8] as String? ?? '').trim();
        final lessonIndex = item[9] as int;
        if (lessonIndex < 0 || lessonIndex >= lessons.length) {
          fail('$id: lesson index $lessonIndex is outside ${lessons.length} '
              'lessons in grade $g');
        }
        final lessonName = lessons[lessonIndex];

        if (disabled.contains(id)) {
          skippedDisabled++;
          continue;
        }

        List<String> choices;
        int correctIndex;
        String kind = 'choice';
        var acceptedAnswers = const <String>[];

        if (type == 'mcq') {
          final raw = (item[5] as List?) ?? const [];
          choices = raw.map((c) => c.toString().trim()).toList();
          if (choices.length < 2 || choices.length > 6) {
            fail('$id: ${choices.length} choices, the app shows 2 to 6');
          }
          final answer = (item[6] as String).trim();
          correctIndex = choices.indexOf(answer);
          if (correctIndex < 0) {
            fail('$id: the answer "$answer" is not one of the choices');
          }
        } else if (type == 'tf') {
          final answer = (item[6] as String).trim();
          if (answer != 'صح' && answer != 'خطأ') {
            fail('$id: a true/false answer is "$answer", not صح or خطأ');
          }
          choices = const ['صح', 'خطأ'];
          correctIndex = answer == 'صح' ? 0 : 1;
        } else if (type == 'fb') {
          // A fill-in question is answered by typing. It is kept as a written
          // question: no choices, and the answer plus every accepted spelling
          // that came with it. The matching rules live on the server, in one
          // place, so they can change without touching the bank.
          final answer = (item[6] as String).trim();
          if (answer.isEmpty) fail('$id: a fill-in question has no answer');
          acceptedAnswers = <String>[answer];
          for (final alternative in (item[7] as List?) ?? const []) {
            final text = alternative.toString().trim();
            if (text.isNotEmpty && !acceptedAnswers.contains(text)) {
              acceptedAnswers = [...acceptedAnswers, text];
            }
          }
          choices = const [];
          correctIndex = 0;
          kind = 'written';
          writtenKept++;
        } else {
          fail('$id: question type "$type" is not one I know');
        }

        // The build has no unit field, so the lesson name stays a lesson name.
        // Calling it a unit would put a wrong word in the data.
        lessonNames.add(lessonName);

        byTerm[termOne] = (byTerm[termOne] ?? 0) + 1;
        byTermSubject['$termOne/$subjectId'] =
            (byTermSubject['$termOne/$subjectId'] ?? 0) + 1;
        byTermType['$termOne/$type'] = (byTermType['$termOne/$type'] ?? 0) + 1;
        byGrade[g] = (byGrade[g] ?? 0) + 1;

        questions.add({
          'id': id,
          'subject_id': subjectId,
          'grade': g,
          'term': termOne,
          'unit': '',
          'lesson': lessonName,
          'kind': kind,
          'accepted_answers': acceptedAnswers,
          'difficulty': difficulty,
          'prompt': prompt,
          'options': choices,
          'correct_index': correctIndex,
          'explanation': explanation,
          'image_path': null,
        });
      }
    }
  }

  // Term two: the four JSON banks, read with the same rules the term-two
  // importer used, so the two terms land in one pack in one shape.
  final bankDir = Directory(build.parent.path);
  for (final entry in termTwoBanks.entries) {
    final file = _findFile(bankDir, entry.value);
    if (file == null) fail('no term-two bank for ${entry.key} in ${bankDir.path}');
    final raw = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final meta = raw['meta'] as Map<String, dynamic>;
    final items = raw['items'] as List<dynamic>;
    final declared = meta['item_count'];
    if (declared is int && declared != items.length) {
      fail('${file.path}: meta says $declared items, file has ${items.length}');
    }
    for (final rawItem in items) {
      final item = (rawItem as Map).cast<String, dynamic>();
      final id = item['id'] as String?;
      if (id == null || id.isEmpty) fail('${file.path}: an item has no id');
      if (!seenIds.add(id)) fail('duplicate question id across the banks: $id');
      if (item['type'] != 'mcq') {
        fail('$id: term two carries only mcq here, found ${item['type']}');
      }
      if (item['subject'] != entry.key) {
        fail('$id: subject is ${item['subject']}, file is ${entry.key}');
      }
      final grade = item['grade'] as int?;
      if (grade == null || grade < 1 || grade > 6) fail('$id: bad grade $grade');
      final difficulty = item['difficulty'] as int?;
      if (difficulty == null || difficulty < 1 || difficulty > 3) {
        fail('$id: difficulty must be 1, 2 or 3, found $difficulty');
      }
      final choices = (item['choices'] as List?)?.cast<dynamic>() ?? const [];
      if (choices.length < 2 || choices.length > 6) {
        fail('$id: ${choices.length} choices, the app shows 2 to 6');
      }
      final correct = item['correct_index'] as int?;
      if (correct == null || correct < 0 || correct >= choices.length) {
        fail('$id: correct_index $correct is outside ${choices.length} choices');
      }
      final prompt = (item['question'] as String?)?.trim() ?? '';
      if (prompt.isEmpty) fail('$id: empty question');

      byTerm[termTwo] = (byTerm[termTwo] ?? 0) + 1;
      byTermSubject['$termTwo/${entry.key}'] =
          (byTermSubject['$termTwo/${entry.key}'] ?? 0) + 1;
      byTermType['$termTwo/mcq'] = (byTermType['$termTwo/mcq'] ?? 0) + 1;

      questions.add({
        'id': id,
        'subject_id': entry.key,
        'grade': grade,
        'term': termTwo,
        'unit': (item['unit'] as String?)?.trim() ?? '',
        'lesson': (item['lesson'] as String?)?.trim() ?? '',
        'kind': 'choice',
        'accepted_answers': const <String>[],
        'difficulty': difficulty,
        'prompt': prompt,
        'options': choices.map((c) => c?.toString() ?? '').toList(),
        'correct_index': correct,
        'explanation': (item['explanation'] as String?)?.trim() ?? '',
        'image_path': null,
      });
    }
  }

  if (questions.isEmpty) fail('no questions read');

  // A stable order, so running it twice produces the same file twice.
  final subjectOrder = {
    for (var i = 0; i < knownSubjects.length; i++) knownSubjects[i]['id']!: i,
  };
  questions.sort((a, b) {
    final byTermOrder =
        (a['term'] as int).compareTo(b['term'] as int);
    if (byTermOrder != 0) return byTermOrder;
    final bySubject = (subjectOrder[a['subject_id']] ?? 99)
        .compareTo(subjectOrder[b['subject_id']] ?? 99);
    if (bySubject != 0) return bySubject;
    final byGradeValue = (a['grade'] as int).compareTo(b['grade'] as int);
    if (byGradeValue != 0) return byGradeValue;
    return (a['id'] as String).compareTo(b['id'] as String);
  });

  // ---- what the dry run says ------------------------------------------------
  stdout.writeln('live build: ${build.path}');
  stdout.writeln('grades in the build: ${grades.length}');
  stdout.writeln('questions kept: ${questions.length}  $byTerm');
  stdout.writeln('by term/subject: $byTermSubject');
  stdout.writeln('by term/type: $byTermType');
  stdout.writeln('term one by grade: $byGrade');
  stdout.writeln('');
  stdout.writeln('written questions (fill in the blank): $writtenKept kept as '
      'kind=written with their accepted answers');
  stdout.writeln('');
  stdout.writeln('what I did NOT import, and why:');
  stdout.writeln('  items the build itself disables: $skippedDisabled');
  stdout.writeln('  extra "ar" items found in the build: $arItemsSeen'
      '${includeAr ? ' (imported: --include-ar)' : ' (not imported: pass --include-ar to take them)'}');
  stdout.writeln('  items with an eleventh slug field: $slugFieldSeen '
      '(kept, the slug is dropped)');
  stdout.writeln('');
  stdout.writeln('term one grouping: the build has NO unit field. '
      '${lessonNames.length} distinct lesson names went into the lesson '
      'column and unit was left empty.');
  stdout.writeln('  A lesson is not called a unit here. Real units need a '
      'lesson-to-unit map from Emad.');

  if (!write) {
    stdout.writeln('');
    stdout.writeln('dry run: nothing written. Add --write to write '
        '$assetPath and $migrationPath.');
    return;
  }

  final existing =
      jsonDecode(File(assetPath).readAsStringSync()) as Map<String, dynamic>;
  final characters = existing['characters'] as List<dynamic>;

  final pack = {
    'version': packVersion,
    'label': packLabel,
    'schema_version': schemaVersion,
    'published_at': publishedAt,
    'subjects': knownSubjects,
    'questions': questions,
    'characters': characters,
  };

  File(assetPath)
      .writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(pack)}\n');
  File(migrationPath).writeAsStringSync(_migration(questions));

  stdout.writeln('');
  stdout.writeln('wrote $assetPath (pack version $packVersion, '
      'schema $schemaVersion)');
  stdout.writeln('wrote $migrationPath');
}

/// Pull `window.NAME=<json>` out of the build and return just the JSON text.
///
/// The value is a JSON literal, so it is found by counting brackets while
/// skipping over quoted text: a `]` inside a question prompt must not end it.
String _global(String html, String name) {
  final at = html.indexOf('$name=');
  if (at < 0) fail('the build has no $name');
  var i = at + name.length + 1;
  while (i < html.length && html[i].trim().isEmpty) {
    i++;
  }
  final open = html[i];
  final close = open == '[' ? ']' : '}';
  var depth = 0;
  var inString = false;
  var escaped = false;
  final start = i;
  while (i < html.length) {
    final ch = html[i];
    if (inString) {
      if (escaped) {
        escaped = false;
      } else if (ch == '\\') {
        escaped = true;
      } else if (ch == '"') {
        inString = false;
      }
    } else if (ch == '"') {
      inString = true;
    } else if (ch == open) {
      depth++;
    } else if (ch == close) {
      depth--;
      if (depth == 0) return html.substring(start, i + 1);
    }
    i++;
  }
  fail('$name never closes');
}

/// The ids the build itself hides from play.
Set<String> _disabledIds(String html) {
  final at = html.indexOf('window.DISABLED_QUESTIONS=');
  if (at < 0) return const {};
  final items =
      jsonDecode(_global(html, 'window.DISABLED_QUESTIONS')) as List;
  return {
    for (final item in items)
      if (item is List && item.isNotEmpty) item.first as String,
  };
}

File? _findFile(Directory dir, String pattern) {
  final wanted = pattern.substring(0, pattern.indexOf('*'));
  final hits = dir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.split('/').last.startsWith(wanted))
      .toList();
  if (hits.length > 1) {
    fail('more than one bank file matches $wanted: '
        '${hits.map((f) => f.path).join(', ')}');
  }
  return hits.isEmpty ? null : hits.first;
}

String _q(String value) {
  if (value.contains(r'$q$')) {
    fail('a text contains the SQL quoting token \$q\$: $value');
  }
  return '\$q\$$value\$q\$';
}

String _migration(List<Map<String, dynamic>> questions) {
  final b = StringBuffer();

  void line([String text = '']) => b.writeln(text);

  line('-- Content pack $packVersion: both terms in one pack.');
  line('--');
  line('-- Generated by tool/import_live_bank.dart from the live game build');
  line('-- (term one) and the four term-two bank files. Do not edit by hand:');
  line('-- change the source and run the importer again, so the app asset and');
  line('-- the server rows cannot drift apart.');
  line('--');
  line('-- Why one pack: the game shows a term switch, and a term with no rows');
  line('-- would open an empty round. A phone that holds this pack holds both');
  line('-- terms, so nobody has to swap packs.');
  line();
  line('-- A question is answered either by choosing one of its options or by');
  line('-- writing the answer. Both live in the same table, so one round can');
  line('-- draw either without a second list to keep in step.');
  line('alter table v2.questions');
  line("  add column if not exists kind text not null default 'choice';");
  line('alter table v2.questions');
  line('  add column if not exists accepted_answers jsonb '
      "not null default '[]'::jsonb;");
  line('alter table v2.questions drop constraint if exists questions_kind_check;');
  line('alter table v2.questions add constraint questions_kind_check');
  line("  check (kind in ('choice', 'written'));");
  line();
  line('-- Grades four to six carry a technology subject, so the subject row');
  line('-- has to exist before their questions can point at it.');
  line('insert into v2.subjects (id, name, character_id) values');
  line(knownSubjects
      .where((s) => s['id'] == 'ict')
      .map((s) => '  (${_q(s['id']!)}, ${_q(s['name']!)}, null)')
      .join(',\n'));
  line('on conflict (id) do update set name = excluded.name;');
  line();
  line('-- Exactly one pack is live. The old one is switched off first: a');
  line('-- unique index allows one active pack at a time, and two statements in');
  line('-- one transaction still have to respect it in order.');
  line('update v2.content_packs set is_active = false where is_active;');
  line();
  line('insert into v2.content_packs (version, label, schema_version, is_active, published_at)');
  line('values ($packVersion, ${_q(packLabel)}, $schemaVersion, true, ${_q(publishedAt)})');
  line('on conflict (version) do update set');
  line('  label = excluded.label,');
  line('  schema_version = excluded.schema_version,');
  line('  published_at = excluded.published_at,');
  line('  is_active = true;');
  line();
  line('-- The term-two rows already on the server move into the new pack, so');
  line('-- both terms really do live in one pack and the older pack can go.');
  line('update v2.questions');
  line('   set pack_id = (select id from v2.content_packs where version = $packVersion)');
  line(' where pack_id in (select id from v2.content_packs where version = 3);');
  line();
  line('delete from v2.content_packs where version = 3;');
  line();
  line('-- Pack 2 keeps its six starter questions and stays inactive: it is not');
  line('-- part of this pack, so the app never shows them again.');
  line();
  line('insert into v2.questions (id, pack_id, subject_id, grade, term, unit, lesson,');
  line('                          difficulty, prompt, options, correct_index, explanation,');
  line('                          image_path, kind, accepted_answers)');
  line('select v.id, p.id, v.subject_id, v.grade, v.term, v.unit, v.lesson,');
  line('       v.difficulty, v.prompt, v.options, v.correct_index, v.explanation,');
  line('       v.image_path, v.kind, v.accepted_answers');
  line('from v2.content_packs p');
  line('cross join (values');

  final rows = <String>[];
  for (final q in questions) {
    final options = jsonEncode(q['options']);
    rows.add('  (${_q(q['id'] as String)}, ${_q(q['subject_id'] as String)}, '
        '${q['grade']}, ${q['term']}, ${_q(q['unit'] as String)}, '
        '${_q(q['lesson'] as String)}, ${q['difficulty']}, '
        '${_q(q['prompt'] as String)}, ${_q(options)}::jsonb, '
        '${q['correct_index']}, ${_q(q['explanation'] as String)}, null, '
        '${_q(q['kind'] as String)}, '
        '${_q(jsonEncode(q['accepted_answers']))}::jsonb)');
  }
  line(rows.join(',\n'));
  line(') as v(id, subject_id, grade, term, unit, lesson, difficulty, prompt,');
  line('        options, correct_index, explanation, image_path, kind,');
  line('        accepted_answers)');
  line('where p.version = $packVersion');
  line('on conflict (id) do update set');
  line('  pack_id = excluded.pack_id,');
  line('  subject_id = excluded.subject_id,');
  line('  grade = excluded.grade,');
  line('  term = excluded.term,');
  line('  unit = excluded.unit,');
  line('  lesson = excluded.lesson,');
  line('  difficulty = excluded.difficulty,');
  line('  prompt = excluded.prompt,');
  line('  options = excluded.options,');
  line('  correct_index = excluded.correct_index,');
  line('  explanation = excluded.explanation,');
  line('  image_path = excluded.image_path,');
  line('  kind = excluded.kind,');
  line('  accepted_answers = excluded.accepted_answers;');

  return b.toString();
}

Never fail(String message) {
  stderr.writeln('import failed: $message');
  exit(1);
}
