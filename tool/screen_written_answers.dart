// Screens the written questions in the content pack against Emad's condition:
// a question whose answer could be marked wrong while being right does not
// ship. The rules live in lib/features/content/domain/written_safety.dart, so
// the app and this report cannot disagree.
//
//   dart run tool/screen_written_answers.dart
//
// It reads assets/content/content_pack.json and writes nothing. The list it
// prints is the review queue, by reason and by grade.

import 'dart:convert';
import 'dart:io';

import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/content/domain/written_safety.dart';

void main(List<String> args) {
  final raw = jsonDecode(File('assets/content/content_pack.json').readAsStringSync())
      as Map<String, dynamic>;
  final pack = ContentPack.fromJson(raw);

  final written = pack.questions.where((q) => q.kind == QuestionKind.written).toList();

  // Two readings of the same bank: the fold the server runs today, and the fold
  // after migration 20261219001200 unifies the letter forms.
  void report(String title, {required bool foldLetterForms, required bool list}) {
    final held = <String, int>{};
    final heldIds = <String>[];
    final byGrade = <int, List<int>>{};
    var safe = 0;

    for (final question in written) {
      final holds = writtenAnswerHolds(question.acceptedAnswers,
          foldLetterForms: foldLetterForms);
      byGrade.putIfAbsent(question.grade, () => [0, 0]);
      if (holds.isEmpty) {
        safe++;
        byGrade[question.grade]![0]++;
      } else {
        byGrade[question.grade]![1]++;
        for (final reason in holds) {
          held[reason] = (held[reason] ?? 0) + 1;
        }
        heldIds.add('${question.id}\t${question.grade}\t'
            '${question.acceptedAnswers.join(" / ")}\t${holds.join(", ")}');
      }
    }

    stdout.writeln('');
    stdout.writeln('== $title ==');
    stdout.writeln('written questions in the pack: ${written.length}');
    stdout.writeln('safe to ask                 : $safe');
    stdout.writeln('held for review             : ${written.length - safe}');
    stdout.writeln('held by reason (a question can have more than one):');
    final reasons = held.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final entry in reasons) {
      stdout.writeln('  ${entry.key}: ${entry.value}');
    }
    stdout.writeln('by grade (safe / held):');
    for (final grade in byGrade.keys.toList()..sort()) {
      final row = byGrade[grade]!;
      stdout.writeln('  grade $grade: ${row[0]} / ${row[1]}');
    }

    if (list) {
      final out = File('/downloads/written_questions_to_check.txt');
      out.writeAsStringSync('id\tgrade\taccepted answers\treasons\n'
          '${heldIds.join("\n")}\n');
      stdout.writeln('wrote ${out.path} (${heldIds.length} rows)');
    }
  }

  report('the fold the server runs today',
      foldLetterForms: false, list: args.contains('--list'));
  report('after the fold the audit settled (01200 and 01300)',
      foldLetterForms: true, list: args.contains('--list'));

}
