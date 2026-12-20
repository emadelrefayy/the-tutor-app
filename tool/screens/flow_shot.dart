// Walks the student journey and writes a PNG for every screen, at phone size,
// with the app's own theme, font and the shipped content pack.
//
//   flutter test tool/screens/flow_shot.dart
//
// The network is stood in for: the pack is the bundled one, the server's verdict
// on an answer is the only thing faked. Everything else is the real widget tree.
// Writes to /downloads/. Not part of the suite in test/.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:exam_night/app.dart';
import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/storage/file_store.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/core/errors/app_failure.dart';
import 'package:exam_night/features/auth/domain/auth_repository.dart';
import 'package:exam_night/features/auth/domain/student_session.dart';
import 'package:exam_night/features/balance/domain/balance_repository.dart';
import 'package:exam_night/features/balance/domain/student_balance.dart';
import 'package:exam_night/features/characters/presentation/characters_controller.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/content/presentation/content_pack_controller.dart';
import 'package:exam_night/features/dashboard/domain/honour_entry_row.dart';
import 'package:exam_night/features/dashboard/domain/roster_student.dart';
import 'package:exam_night/features/dashboard/domain/teacher_repository.dart';
import 'package:exam_night/features/dashboard/domain/week_board_row.dart';
import 'package:exam_night/features/dashboard/presentation/dashboard_controller.dart';
import 'package:exam_night/features/leaderboard/domain/leaderboard.dart';
import 'package:exam_night/features/leaderboard/domain/leaderboard_repository.dart';
import 'package:exam_night/features/play/domain/attempt_outcome.dart';
import 'package:exam_night/features/play/domain/round_state.dart';
import 'package:exam_night/features/play/presentation/play_controller.dart';
import 'package:exam_night/features/play/presentation/play_view.dart';
import 'package:exam_night/features/presence/domain/presence_repository.dart';
import 'package:exam_night/features/presence/domain/presence_snapshot.dart';
import 'package:exam_night/features/school/data/school_type_store.dart';
import 'package:exam_night/features/school/domain/school_type.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _session = StudentSession(
  token: 'shot-token',
  studentId: 'shot-student',
  displayName: 'طالب تجربة',
  grade: 4,
  signedInAt: DateTime.utc(2026, 12, 20),
);

class _FakeAuth implements AuthRepository {
  @override
  Future<StudentSession?> restoreSession() async => _session;
  @override
  Future<StudentSession> login({required String name, required String number, required String pin}) async => _session;
  @override
  Future<void> signOut() async {}
}

class _FakeBalance implements BalanceRepository {
  int value = 500;
  @override
  Future<StudentBalance?> localBalance(int grade) async => _row();
  @override
  Future<StudentBalance> applyDelta(int grade, int delta) async {
    value += delta;
    return _row();
  }
  @override
  Future<StudentBalance?> refresh(int grade, String token) async => _row();
  @override
  Future<void> sync(String token) async {}
  StudentBalance _row() => StudentBalance(
        grade: 4,
        balance: value,
        updatedAt: DateTime.utc(2026, 12, 20),
      );
}

class _FakePresence implements PresenceRepository {
  @override
  Stream<PresenceSnapshot> watch({
    required String token,
    required String studentId,
    required String displayName,
    required int grade,
  }) =>
      Stream<PresenceSnapshot>.value(const PresenceSnapshot(
        online: [
          OnlineStudent(studentId: 'a', displayName: 'ياسمين', grade: 4),
          OnlineStudent(studentId: 'b', displayName: 'عمر', grade: 4),
        ],
        source: PresenceSource.heartbeat,
        updatedAt: null,
      ));
  @override
  Future<void> stop() async {}
}

class _FakeSubmitter implements AttemptSubmitter {
  int calls = 0;
  @override
  Future<AttemptOutcome> submit({
    required String token,
    required String questionId,
    required bool hintUsed,
    int? chosenIndex,
    String? writtenAnswer,
  }) async {
    calls++;
    final right = calls.isEven;
    return AttemptOutcome(
      saved: true,
      correct: right,
      points: right ? 10 : 0,
      duplicate: false,
      capped: false,
    );
  }
}

class _FakeLeaderboard implements LeaderboardRepository {
  @override
  Future<Leaderboard> fetch(String token) async => Leaderboard.fromRows(const [
        {'scope': 'grade', 'grade': 4, 'rank': 1, 'student_id': 's1', 'display_name': 'ياسين هاني', 'points': 480},
        {'scope': 'grade', 'grade': 4, 'rank': 2, 'student_id': 's2', 'display_name': 'سلمى محمود', 'points': 320},
        {'scope': 'grade', 'grade': 4, 'rank': 3, 'student_id': 's3', 'display_name': 'مالك إبراهيم', 'points': 150},
        {'scope': 'grade', 'grade': 4, 'rank': 4, 'student_id': 's4', 'display_name': 'سلمى', 'points': 90},
        {'scope': 'overall', 'grade': 4, 'rank': 1, 'student_id': 's1', 'display_name': 'ياسين هاني', 'points': 480},
      ]);
}

class _FakeTeacher implements TeacherRepository {
  @override
  Future<TeacherRoster> roster(String teacherKey) async => TeacherRoster(
        onlineCount: 2,
        students: const [
          RosterStudent(studentId: 's1', displayName: 'ياسين هاني', grade: 4, studentNumber: 1, balance: 13335, pinSet: true),
          RosterStudent(studentId: 's2', displayName: 'سلمى محمود', grade: 4, studentNumber: 2, balance: 500, pinSet: true),
          RosterStudent(studentId: 's3', displayName: 'مالك إبراهيم', grade: 4, studentNumber: 3, balance: 540, pinSet: false),
        ],
      );
  @override
  Future<RosterStudent> addStudent({required String teacherKey, required String name, required int grade}) async =>
      throw UnimplementedError();
  @override
  Future<void> resetPin({required String teacherKey, required String studentId}) async {}
  @override
  Future<List<WeekBoardRow>> weekBoard(String teacherKey) async => const [
        WeekBoardRow(place: 1, studentId: 's1', displayName: 'ياسين هاني', grade: 4, weekPoints: 480, daysPlayed: 4, correct: 41, answered: 48),
        WeekBoardRow(place: 2, studentId: 's2', displayName: 'سلمى محمود', grade: 4, weekPoints: 320, daysPlayed: 3, correct: 30, answered: 40),
      ];
  @override
  Future<List<HonourEntryRow>> honourEntries(String teacherKey) async => const [
        HonourEntryRow(entryId: 'e1', studentId: 's1', displayName: 'ياسين هاني', grade: 4, achievement: 'أتقن الكسور في تحدي الأسبوع', photoStatus: 'approved', hasConsent: true),
      ];
  @override
  Future<void> recordConsent({required String teacherKey, required String entryId, required String reference}) async {}
  @override
  Future<void> reviewHonourPhoto({required String teacherKey, required String entryId, required bool approve, String? reason}) async {}
  @override
  Future<void> grantHonour({required String teacherKey, required String studentId, required String achievement}) async {}
}

Future<void> _shoot(WidgetTester tester, String path) async {
  final boundary = tester.firstRenderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  late ContentPack pack;

  setUpAll(() async {
    pack = ContentPack.fromJson(
      jsonDecode(File('assets/content/content_pack.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    const families = {
      'Tajawal': 'assets/fonts/Tajawal-Regular.ttf',
      'Roboto': 'assets/fonts/Tajawal-Regular.ttf',
      'MaterialIcons':
          '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    };
    for (final entry in families.entries) {
      final file = File(entry.value);
      if (!file.existsSync()) continue;
      final loader = FontLoader(entry.key)
        ..addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)));
      await loader.load();
    }
  });

  testWidgets('every screen, in the order a student meets it', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    await SchoolTypeStore(kv).write(SchoolType.government);
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        fileStoreProvider.overrideWithValue(FileStore(directory: Directory.systemTemp.createTempSync('flow'))),
        authRepositoryProvider.overrideWithValue(_FakeAuth()),
        contentPackProvider.overrideWith((ref) async => pack),
        charactersProvider.overrideWith((ref) async => pack.characters),
        balanceRepositoryProvider.overrideWithValue(_FakeBalance()),
        presenceRepositoryProvider.overrideWithValue(_FakePresence()),
        attemptSubmitterProvider.overrideWithValue(_FakeSubmitter()),
        leaderboardRepositoryProvider.overrideWithValue(_FakeLeaderboard()),
        teacherRepositoryProvider.overrideWithValue(_FakeTeacher()),
        teacherKeyProvider.overrideWith((ref) => 'key'),
        contentRefreshProvider.overrideWith((ref) async => false),
      ],
      child: const RepaintBoundary(child: ExamNightApp()),
    ));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/flow_01_home.png');

    // The subjects card sits under the balance and content cards: scroll to it.
    await tester.drag(find.byType(ListView).first, const Offset(0, -420));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/flow_02_subjects.png');

    // The student picks a subject and a term; that opens the round.
    await tester.tap(find.text('الترم الأول').first);
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/flow_03_round_choice.png');
    // Read the round from the controller: the term switch is also an ink-well,
    // so tapping "the first one" would switch terms instead of answering.
    RoundState? round() => ProviderScope.containerOf(
          tester.element(find.byType(PlayView)),
        ).read(playControllerProvider);

    Future<void> answerOne() async {
      final state = round();
      if (state == null ||
          state.current == null ||
          state.isFinished ||
          state.isAnswered) {
        return;
      }
      final question = state.current!;
      if (question.kind == QuestionKind.written) {
        await _shoot(tester, '/downloads/flow_05_written.png');
        await tester.enterText(find.byType(TextField).first, 'اجابة الطالب');
        await tester.pump();
        await tester.tap(find.text('تحقّق'));
        await tester.pumpAndSettle();
        await _shoot(tester, '/downloads/flow_06_written_answered.png');
      } else {
        final target = question.options.first;
        await tester.tap(find.text(target).first);
        await tester.pumpAndSettle();
      }
    }

    await answerOne();
    await _shoot(tester, '/downloads/flow_04_answered_wrong.png');
    final next = find.text('السؤال اللي بعده');
    if (next.evaluate().isNotEmpty) await tester.tap(next.first);
    await tester.pumpAndSettle();
    await answerOne();
    await _shoot(tester, '/downloads/flow_05_answered_right.png');

    for (int i = 0; i < 14; i++) {
      if (round()?.isFinished ?? true) break;
      final again = find.text('السؤال اللي بعده');
      if (again.evaluate().isNotEmpty) {
        await tester.tap(again.first);
        await tester.pumpAndSettle();
      }
      await answerOne();
    }
    final finish = find.text('خلصت الجولة');
    if (finish.evaluate().isNotEmpty) {
      await tester.tap(finish.first);
      await tester.pumpAndSettle();
    }
    await _shoot(tester, '/downloads/flow_08_round_end.png');

    // Back to the subjects, then the school-year screen from the grade chip.
    final another = find.text('مادة تانية');
    if (another.evaluate().isNotEmpty) {
      await tester.tap(another.first);
      await tester.pumpAndSettle();
    }
    // Back on the page, scroll up to the school-year pill and open it.
    await tester.drag(find.byType(ListView).first, const Offset(0, 1400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('السنة الدراسية: الصف الرابع'));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/flow_15_grade.png');
    // The grade screen pops itself: pageBack looks for a widget type this
    // Material back button is not.
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.leaderboard_outlined));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/flow_09_leaderboard.png');

    await tester.tap(find.byIcon(Icons.emoji_people_outlined));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/flow_10_characters.png');

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/flow_11_me.png');

    await tester.tap(find.text('لوحة المدرّس'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'key');
    await tester.tap(find.text('افتح اللوحة'));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/flow_12_dashboard_students.png');

    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('a language school on the starter pack: both notices', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    await SchoolTypeStore(kv).write(SchoolType.language);
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        fileStoreProvider.overrideWithValue(FileStore(directory: Directory.systemTemp.createTempSync('lang'))),
        authRepositoryProvider.overrideWithValue(_FakeAuth()),
        contentPackProvider.overrideWith((ref) async => pack),
        charactersProvider.overrideWith((ref) async => pack.characters),
        balanceRepositoryProvider.overrideWithValue(_FakeBalance()),
        presenceRepositoryProvider.overrideWithValue(_FakePresence()),
        attemptSubmitterProvider.overrideWithValue(_FakeSubmitter()),
        leaderboardRepositoryProvider.overrideWithValue(_FakeLeaderboard()),
        teacherRepositoryProvider.overrideWithValue(_FakeTeacher()),
        teacherKeyProvider.overrideWith((ref) => 'key'),
        contentRefreshProvider.overrideWith((ref) async => false),
      ],
      child: const RepaintBoundary(child: ExamNightApp()),
    ));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/flow_13_language_starter.png');
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/flow_14_language_subjects.png');
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('the door: the login screen, and what a wrong PIN says',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        authRepositoryProvider.overrideWithValue(_RejectingAuth()),
      ],
      child: const RepaintBoundary(child: ExamNightApp()),
    ));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/flow_00_login.png');

    await tester.enterText(find.byType(TextFormField).at(0), 'طالب تجربة');
    await tester.enterText(find.byType(TextFormField).at(1), '99');
    await tester.enterText(find.byType(TextFormField).at(2), '0000');
    await tester.pump();
    await tester.tap(find.text('دخول'));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/flow_00b_login_error.png');
  }, timeout: const Timeout(Duration(minutes: 2)));
}

/// Refuses the login the way the server does, so the screen can be seen saying
/// so.
class _RejectingAuth implements AuthRepository {
  @override
  Future<StudentSession?> restoreSession() async => null;
  @override
  Future<StudentSession> login({
    required String name,
    required String number,
    required String pin,
  }) async =>
      throw const AppFailure(FailureCode.invalidCredentials);
  @override
  Future<void> signOut() async {}
}
