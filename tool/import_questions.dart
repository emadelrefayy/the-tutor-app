// Importer: the question banks Emad writes as JSON, into the app's content pack
// and into the server migration that carries the same content.
//
// The input is one JSON file per subject, in the documented shape:
//
//   {
//     "meta": { "grade": 1, "subject": "arabic", "subject_ar": "اللغة العربية",
//               "term": 2, "curriculum": "...", "book_file": "...",
//               "book_pages": "...", "item_count": 427, "format_version": 1 },
//     "items": [
//       { "id": "g1-ar-u1-q001", "grade": 1, "subject": "arabic", "term": 2,
//         "unit": "الوحدة الأولى: ماذا أرى؟", "unit_number": 1,
//         "lesson": "مراجعة على ما سبق", "type": "mcq",
//         "question": "...", "choices": ["أ", "ب", "ج", "د"],
//         "correct_index": 2, "explanation": "...", "difficulty": 1,
//         "source": "book_exercise", "page": 7 }
//     ]
//   }
//
// Run it from the project root:
//
//   dart run tool/import_questions.dart /downloads
//
// It writes two files and nothing else:
//   assets/content/content_pack.json                        the pack the app ships with
//   supabase/migrations/20261219000600_content_pack_3.sql    the same pack, on the server
//
// It refuses to write anything if one item is malformed, because a bank that is
// half imported is worse than a bank that failed loudly.

import 'dart:convert';
import 'dart:io';

/// The subjects in the order the pack lists them, with the Arabic name the app
/// shows. A subject that arrives in a bank but is missing here is an error, not
/// a silent new row: the name is a product decision.
///
/// `character_id` is empty on purpose. The subjects used to name characters
/// that were never created (nour, seif, lina, omar, mariam, ziad), so the
/// reference pointed at nothing. The four real characters live in the pack's
/// `characters` list, and a subject does not need to own one.
const List<Map<String, String>> knownSubjects = [
  {'id': 'arabic', 'name': 'عربي', 'character_id': ''},
  {'id': 'islamic_religion', 'name': 'تربية دينية', 'character_id': ''},
  {'id': 'math', 'name': 'رياضيات', 'character_id': ''},
  {'id': 'english', 'name': 'إنجليزي', 'character_id': ''},
  {'id': 'science', 'name': 'علوم', 'character_id': ''},
  {'id': 'social_studies', 'name': 'دراسات', 'character_id': ''},
  {'id': 'art', 'name': 'رسم', 'character_id': ''},
];

/// The pack version and the format it speaks. Bump [packVersion] for new
/// content; bump [schemaVersion] only when the shape of a question changes, and
/// then bump AppConfig.contentSchemaVersion with it.
const int packVersion = 3;
const int schemaVersion = 2;
const String packLabel = 'بنك أسئلة الترم الثاني — الصف الأول';
const String publishedAt = '2026-12-19T00:00:00Z';

/// The bank files to read, by subject. The file name carries a short hash, so
/// the pattern matches on the stable prefix.
const Map<String, String> bankFiles = {
  'arabic': 'arabic_g1_term2-*.json',
  'islamic_religion': 'islamic_religion_g1_term2-*.json',
  'math': 'math_g1_term2-*.json',
  'english': 'english_g1_term2-*.json',
};

/// Where the two outputs go, relative to the project root.
const String assetPath = 'assets/content/content_pack.json';
const String migrationPath =
    'supabase/migrations/20261219000600_content_pack_3.sql';

void main(List<String> args) {
  final bankDir = Directory(args.isNotEmpty ? args.first : '/downloads');
  if (!bankDir.existsSync()) {
    fail('bank folder not found: ${bankDir.path}');
  }

  final questions = <Map<String, dynamic>>[];
  final seenIds = <String>{};
  final perSubject = <String, int>{};
  final perDifficulty = <int, int>{};

  for (final subject in knownSubjects) {
    final pattern = bankFiles[subject['id']];
    if (pattern == null) continue;
    final file = _findFile(bankDir, pattern);
    if (file == null) {
      fail('no bank file for ${subject['id']} in ${bankDir.path}');
    }

    final raw = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final meta = raw['meta'] as Map<String, dynamic>;
    final items = raw['items'] as List<dynamic>;
    final declared = meta['item_count'];
    if (declared is int && declared != items.length) {
      fail('${file.path}: meta says $declared items, file has ${items.length}');
    }

    for (final entry in items) {
      final item = (entry as Map).cast<String, dynamic>();
      final id = item['id'] as String?;
      if (id == null || id.isEmpty) fail('${file.path}: an item has no id');
      if (!seenIds.add(id)) fail('duplicate id across the banks: $id');

      if (item['type'] != 'mcq') {
        fail('$id: only mcq items are supported, found ${item['type']}');
      }
      if (item['subject'] != subject['id']) {
        fail('$id: subject is ${item['subject']}, file is ${subject['id']}');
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

      perSubject[subject['id']!] = (perSubject[subject['id']!] ?? 0) + 1;
      perDifficulty[difficulty] = (perDifficulty[difficulty] ?? 0) + 1;

      questions.add({
        'id': id,
        'subject_id': subject['id'],
        'grade': grade,
        'term': item['term'] as int? ?? 2,
        'unit': (item['unit'] as String?)?.trim() ?? '',
        'lesson': (item['lesson'] as String?)?.trim() ?? '',
        'difficulty': difficulty,
        'prompt': prompt,
        'options': choices.map((c) => c?.toString() ?? '').toList(),
        'correct_index': correct,
        'explanation': (item['explanation'] as String?)?.trim() ?? '',
        'image_path': null,
      });
    }
    stdout.writeln('read ${items.length} items from ${file.path}');
  }

  if (questions.isEmpty) fail('no questions read');

  // A stable order, so regenerating the pack produces the same file twice.
  final subjectOrder = {
    for (var i = 0; i < knownSubjects.length; i++) knownSubjects[i]['id']!: i,
  };
  questions.sort((a, b) {
    final bySubject = (subjectOrder[a['subject_id']] ?? 99)
        .compareTo(subjectOrder[b['subject_id']] ?? 99);
    if (bySubject != 0) return bySubject;
    final byGrade = (a['grade'] as int).compareTo(b['grade'] as int);
    if (byGrade != 0) return byGrade;
    return (a['id'] as String).compareTo(b['id'] as String);
  });

  final existing = jsonDecode(File(assetPath).readAsStringSync())
      as Map<String, dynamic>;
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

  File(assetPath).writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(pack)}\n',
  );
  File(migrationPath).writeAsStringSync(_migration(questions));

  stdout.writeln('');
  stdout.writeln('questions: ${questions.length}');
  stdout.writeln('by subject: $perSubject');
  stdout.writeln('by difficulty: $perDifficulty');
  stdout.writeln(
      'grades: ${questions.map((q) => q['grade']).toSet().toList()..sort()}');
  stdout.writeln(
      'wrote $assetPath (pack version $packVersion, schema $schemaVersion)');
  stdout.writeln('wrote $migrationPath');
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

  line('-- Content pack $packVersion: the real term-two bank for grade one.');
  line('--');
  line('-- Generated by tool/import_questions.dart from the four bank files.');
  line('-- Do not edit by hand: edit the bank and run the importer again, so the');
  line('-- app asset and the server rows cannot drift apart.');
  line('--');
  line('-- The six starter questions stay in the table under pack 2 and are not');
  line('-- part of this pack, so the app never shows them again.');
  line();
  line('-- A question now carries the term it belongs to, so term one and term');
  line('-- two can live side by side without a second table.');
  line('alter table v2.questions');
  line('  add column if not exists term smallint not null default 2;');
  line();
  line('-- A subject must not point at a character that was never created. The');
  line('-- first six subjects named six characters that do not exist, so the');
  line('-- reference is dropped here instead of left dangling.');
  line('update v2.subjects');
  line('   set character_id = null');
  line(' where character_id is not null');
  line("   and character_id <> ''");
  line('   and character_id not in (select id from v2.characters);');
  line();
  line('insert into v2.subjects (id, name, character_id) values');
  line(knownSubjects
      .where((s) => s['id'] == 'islamic_religion')
      .map((s) => '  (${_q(s['id']!)}, ${_q(s['name']!)}, null)')
      .join(',\n'));
  line('on conflict (id) do update set');
  line('  name = excluded.name, character_id = excluded.character_id;');
  line();
  line('-- Exactly one pack is live, so a phone that still holds the old pack');
  line('-- downloads this one the next time it opens. The old pack is switched');
  line('-- off first: a unique index allows one live pack at a time, and two');
  line('-- statements in one transaction still have to respect it in order.');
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
  line('insert into v2.questions (id, pack_id, subject_id, grade, term, unit, lesson,');
  line('                          difficulty, prompt, options, correct_index, explanation, image_path)');
  line('select v.id, p.id, v.subject_id, v.grade, v.term, v.unit, v.lesson,');
  line('       v.difficulty, v.prompt, v.options, v.correct_index, v.explanation, v.image_path');
  line('from v2.content_packs p');
  line('cross join (values');

  final rows = <String>[];
  for (final q in questions) {
    final options = jsonEncode(q['options']);
    rows.add('  (${_q(q['id'] as String)}, ${_q(q['subject_id'] as String)}, '
        '${q['grade']}, ${q['term']}, ${_q(q['unit'] as String)}, '
        '${_q(q['lesson'] as String)}, ${q['difficulty']}, '
        '${_q(q['prompt'] as String)}, ${_q(options)}::jsonb, '
        '${q['correct_index']}, ${_q(q['explanation'] as String)}, null)');
  }
  line(rows.join(',\n'));
  line(') as v(id, subject_id, grade, term, unit, lesson, difficulty, prompt,');
  line('        options, correct_index, explanation, image_path)');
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
  line('  image_path = excluded.image_path;');

  return b.toString();
}

Never fail(String message) {
  stderr.writeln('import failed: $message');
  exit(1);
}
