// One real round against the live v2 schema.
//
// This file is NOT part of the normal suite: `flutter test` only runs what is
// under test/, and this lives in test_live/ on purpose. It writes to the real
// v2 schema in Emad's project (students, attempts, attendance, honours) and it
// never touches `public`. Run it by hand:
//
//   flutter test test_live/live_round_test.dart \
//     --dart-define=LIVE_TEACHER_KEY=<the key you set in v2>
//
// The teacher key is not in this file on purpose: a key in the repository is a
// key in the history. set_teacher_key only works once, so whoever runs this
// first fixes the key for the project until the row is deleted.
//
// Every step goes through the same client, the same schema and the same
// data sources the app uses, so a pass here means the app's own path works.

import 'package:exam_night/core/config/app_config.dart';
import 'package:exam_night/core/supabase/typed_client.dart';
import 'package:exam_night/features/auth/data/auth_remote_data_source.dart';
import 'package:exam_night/features/balance/data/balance_remote_data_source.dart';
import 'package:exam_night/features/content/data/content_pack_remote_data_source.dart';
import 'package:exam_night/features/dashboard/data/teacher_remote_data_source.dart';
import 'package:exam_night/features/leaderboard/data/leaderboard_remote_data_source.dart';
import 'package:exam_night/features/play/data/attempt_remote_data_source.dart';
import 'package:exam_night/features/play/domain/attempt_outcome.dart';
import 'package:exam_night/features/play/domain/round_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Pass it with --dart-define; it is deliberately not stored here.
const String teacherKey = String.fromEnvironment('LIVE_TEACHER_KEY');
const String studentName = 'طالب اختبار instinct';
const String studentPin = '1357';

void main() {
  test('one real round against v2', () async {
    final client = SupabaseClient(
      AppConfig.supabaseUrl,
      AppConfig.supabaseAnonKey,
      postgrestOptions: const PostgrestClientOptions(schema: AppConfig.dbSchema),
    );
    final rpc = TypedRpc(client);

    final log = <String>[];
    final failures = <String>[];
    void say(String line) {
      log.add(line);
      // ignore: avoid_print
      print(line);
    }

    Future<void> step(String name, Future<void> Function() body) async {
      try {
        await body();
        say('OK   $name');
      } catch (error) {
        failures.add('$name -> $error');
        say('FAIL $name -> $error');
      }
    }

    // ---------------------------------------------------------- teacher key --
    await step('set_teacher_key', () async {
      try {
        await rpc.callVoid('set_teacher_key', params: {'p_key': teacherKey});
      } catch (error) {
        // It only runs once. A second run keeps the key already set.
        if (!error.toString().contains('not_allowed')) rethrow;
        say('     a teacher key is already set, using it');
      }
    });

    // -------------------------------------------------------- create student --
    String? studentId;
    String? studentNo;
    await step('teacher_add_student', () async {
      final row = await rpc.call<Map<String, dynamic>>(
        'teacher_add_student',
        params: {'p_key': teacherKey, 'p_name': studentName, 'p_grade': 1},
        parse: (data) => (data as Map).cast<String, dynamic>(),
      );
      studentId = row['student_id'] as String?;
      studentNo = '${row['student_no']}';
      say('     student_id=$studentId student_no=$studentNo balance=${row['balance']} pin_set=${row['pin_set']}');
    });

    // ---------------------------------------------------------------- login --
    String? token;
    await step('student_login (through the app data source)', () async {
      final auth = AuthRemoteDataSource(rpc);
      final session = await auth.login(
        name: studentName,
        number: studentNo ?? '1',
        pin: studentPin,
      );
      token = session.token;
      say('     signed in as ${session.displayName}, grade ${session.grade}, token length ${session.token.length}');
    });

    if (token == null) {
      say('STOPPED: no session token, nothing else can run');
      expect(failures, isEmpty, reason: failures.join(' | '));
      return;
    }

    // -------------------------------------------------------------- content --
    List<Map<String, dynamic>> gradeQuestions = const [];
    await step('content_pack (through the app data source)', () async {
      final packs = ContentPackRemoteDataSource(rpc: rpc);
      say('     pack_version = ${await packs.version()}');
      final pack = await packs.fetch(token!);
      if (pack == null) throw StateError('no pack returned');
      gradeQuestions = pack.questions
          .where((q) => q.grade == 1)
          .map((q) => {
                'id': q.id,
                'difficulty': q.difficulty,
                'correct': q.correctIndex,
                'options': q.options.length,
              })
          .toList();
      say('     pack version ${pack.version}, ${pack.questions.length} questions, '
          '${gradeQuestions.length} for grade 1, first three: '
          '${gradeQuestions.take(3).map((q) => q['id']).join(', ')}');
    });

    if (gradeQuestions.length < 3) {
      say('STOPPED: not enough grade 1 questions to play a round');
      expect(failures, isEmpty, reason: failures.join(' | '));
      return;
    }

    // ---------------------------------------------------------------- round --
    final attempts = AttemptRemoteDataSource(rpc);
    Future<AttemptOutcome> attempt(String qid, int chosen, {bool hint = false}) =>
        attempts.submit(
          token: token!,
          questionId: qid,
          chosenIndex: chosen,
          hintUsed: hint,
        );

    await step('submit_attempt: correct answer', () async {
      final q = gradeQuestions[0];
      final r = await attempt(q['id'] as String, q['correct'] as int);
      say('     ${q['id']} correct=${r.correct} points=${r.points} '
          'duplicate=${r.duplicate} capped=${r.capped}');
      say('     UI line: ${attemptMessage(r)}');
    });

    await step('submit_attempt: same question again today', () async {
      final q = gradeQuestions[0];
      final r = await attempt(q['id'] as String, q['correct'] as int);
      say('     ${q['id']} duplicate=${r.duplicate} points=${r.points}');
      say('     UI line: ${attemptMessage(r)}');
    });

    await step('submit_attempt: wrong answer', () async {
      final q = gradeQuestions[1];
      final wrong = ((q['correct'] as int) + 1) % (q['options'] as int);
      final r = await attempt(q['id'] as String, wrong);
      say('     ${q['id']} correct=${r.correct} points=${r.points}');
      say('     UI line: ${attemptMessage(r)}');
    });

    await step('submit_attempt: correct answer with a hint', () async {
      final q = gradeQuestions[2];
      final r = await attempt(q['id'] as String, q['correct'] as int, hint: true);
      say('     ${q['id']} difficulty=${q['difficulty']} hint=true points=${r.points}');
      say('     UI line: ${attemptMessage(r)}');
    });

    // ------------------------------------------------------- what comes back --
    await step('student_balance (through the app data source)', () async {
      final rows = await BalanceRemoteDataSource(rpc).fetch(token!);
      say('     balances: ${rows.map((b) => 'grade ${b.grade} = ${b.balance}').join(', ')}');
    });

    await step('leaderboard (through the app data source)', () async {
      final rows = await LeaderboardRemoteDataSource(rpc).fetch(token!);
      final scopes = <String, int>{};
      for (final row in rows) {
        final scope = row['scope']?.toString() ?? '?';
        scopes[scope] = (scopes[scope] ?? 0) + 1;
      }
      say('     ${rows.length} rows: $scopes');
      for (final row in rows.where((r) => r['scope'] == 'grade')) {
        say('     board ${row['grade']}: ${row['rank']}. ${row['display_name']} = ${row['points']}');
      }
    });

    await step('weekly_board', () async {
      final rows = await rpc.call<List<dynamic>>(
        'weekly_board',
        params: {'p_token': token},
        parse: (data) => (data as List?) ?? const [],
      );
      for (final row in rows.whereType<Map>()) {
        say('     weekly ${row['scope']} grade ${row['grade']}: '
            '${row['rank']}. ${row['display_name']} = ${row['points']}');
      }
    });

    for (final fn in ['student_week', 'student_cups', 'student_attendance']) {
      await step(fn, () async {
        final data = await rpc.call<Object?>(
          fn,
          params: {'p_token': token},
          parse: (data) => data,
        );
        say('     $fn = $data');
      });
    }

    // -------------------------------------------------------------- teacher --
    await step('teacher_roster (through the app data source)', () async {
      final roster = await TeacherRemoteDataSource(rpc).roster(teacherKey);
      say('     ${roster.length} students');
      for (final s in roster) {
        say('     #${s.studentNumber} ${s.displayName} grade ${s.grade} '
            'balance ${s.balance} pin_set ${s.pinSet}');
      }
    });

    await step('teacher_settings', () async {
      final rows = await rpc.call<List<dynamic>>(
        'teacher_settings',
        params: {'p_key': teacherKey},
        parse: (data) => (data as List?) ?? const [],
      );
      final provisional = rows.whereType<Map>().where((r) => r['kind'] == 'provisional').length;
      say('     ${rows.length} settings, $provisional still provisional');
    });

    // -------------------------------------------------------------- honours --
    String? entryId;
    await step('teacher_grant_honour', () async {
      final r = await rpc.call<Map<String, dynamic>>(
        'teacher_grant_honour',
        params: {
          'p_key': teacherKey,
          'p_student_id': studentId,
          'p_achievement': 'أتقن الكسور في اختبار instinct',
        },
        parse: (data) => (data as Map).cast<String, dynamic>(),
      );
      entryId = r['entry_id'] as String?;
      say('     entry_id=$entryId expires_at=${r['expires_at']}');
    });

    await step('teacher_record_consent', () async {
      await rpc.callVoid('teacher_record_consent',
          params: {'p_key': teacherKey, 'p_entry_id': entryId, 'p_ref': 'اختبار instinct'});
    });

    await step('student_submit_honour_photo', () async {
      final r = await rpc.call<Map<String, dynamic>>(
        'student_submit_honour_photo',
        params: {'p_token': token, 'p_entry_id': entryId, 'p_path': 'honour/instinct-test.png'},
        parse: (data) => (data as Map).cast<String, dynamic>(),
      );
      say('     photo_status=${r['photo_status']}');
    });

    await step('honour_board while pending', () async {
      final rows = await rpc.call<List<dynamic>>(
        'honour_board',
        params: {'p_token': token},
        parse: (data) => (data as List?) ?? const [],
      );
      for (final row in rows.whereType<Map>()) {
        say('     board: ${row['display_name']} grade ${row['grade']} '
            'photo=${row['photo_url']} achievement=${row['achievement']}');
      }
    });

    await step('teacher_review_honour_photo (approve)', () async {
      final r = await rpc.call<Map<String, dynamic>>(
        'teacher_review_honour_photo',
        params: {'p_key': teacherKey, 'p_entry_id': entryId, 'p_approve': true},
        parse: (data) => (data as Map).cast<String, dynamic>(),
      );
      say('     photo_status=${r['photo_status']}');
    });

    await step('honour_board after approval', () async {
      final rows = await rpc.call<List<dynamic>>(
        'honour_board',
        params: {'p_token': token},
        parse: (data) => (data as List?) ?? const [],
      );
      for (final row in rows.whereType<Map>()) {
        say('     board: ${row['display_name']} photo=${row['photo_url']}');
      }
    });

    await step('student_honour', () async {
      final data = await rpc.call<Object?>(
        'student_honour',
        params: {'p_token': token},
        parse: (data) => data,
      );
      say('     $data');
    });

    // ---------------------------------------------------------------- close --
    say('');
    say('student_id=$studentId');
    say('failures: ${failures.isEmpty ? 'none' : failures.join(' | ')}');
    expect(failures, isEmpty, reason: failures.join(' | '));
  }, timeout: const Timeout(Duration(minutes: 3)));
}
