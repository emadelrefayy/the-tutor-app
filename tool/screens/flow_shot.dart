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
import 'package:exam_night/features/auth/domain/student_account.dart';
import 'package:exam_night/features/auth/domain/student_session.dart';
import 'package:exam_night/features/balance/domain/balance_repository.dart';
import 'package:exam_night/features/balance/domain/student_balance.dart';
import 'package:exam_night/features/characters/presentation/characters_controller.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/content/presentation/content_pack_controller.dart';
import 'package:exam_night/features/content/presentation/grade_screen.dart';
import 'package:exam_night/features/goal/domain/daily_goal.dart';
import 'package:exam_night/features/ladder/data/ladder_remote_data_source.dart';
import 'package:exam_night/features/ladder/presentation/ladder_controller.dart';
import 'package:exam_night/features/goal/presentation/daily_goal_controller.dart';
import 'package:exam_night/features/leaderboard/domain/leaderboard.dart';
import 'package:exam_night/features/leaderboard/domain/leaderboard_repository.dart';
import 'package:exam_night/features/play/domain/attempt_outcome.dart';
import 'package:exam_night/features/ladder/domain/ladder_state.dart';
import 'package:exam_night/features/play/domain/round_state.dart';
import 'package:exam_night/features/play/domain/play_request.dart';
import 'package:exam_night/features/play/presentation/play_controller.dart';
import 'package:exam_night/features/play/presentation/play_view.dart';
import 'package:exam_night/features/play/presentation/round_screen.dart';
import 'package:exam_night/features/play/presentation/play_view.dart';
import 'package:exam_night/features/report/domain/student_report.dart';
import 'package:exam_night/features/announcement/domain/announcement.dart';
import 'package:exam_night/features/announcement/presentation/announcement_controller.dart';
import 'package:exam_night/features/report/presentation/report_controller.dart';
import 'package:exam_night/features/presence/domain/presence_repository.dart';
import 'package:exam_night/features/presence/domain/presence_snapshot.dart';
import 'package:exam_night/features/school/data/school_type_store.dart';
import 'package:exam_night/features/settings/data/settings_store.dart';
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
  Future<StudentSession> signUp({
    required String name,
    required String password,
    required int grade,
    required String schoolType,
  }) async =>
      _session;
  @override
  Future<StudentSession> signIn({
    required String name,
    required String loginNo,
    required String password,
  }) async =>
      _session;
  @override
  Future<StudentAccount> myAccount(String token) async => StudentAccount(
        name: _session.displayName,
        grade: _session.grade,
        schoolType: 'government',
        loginNo: '4001',
      );
  @override
  Future<void> changePassword({
    required String token,
    required String oldPassword,
    required String newPassword,
  }) async {}
  @override
  Future<StudentSession> updateName({
    required StudentSession session,
    required String name,
  }) async =>
      session;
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

/// Answers the way the server would: it looks the question up, decides right
/// or wrong itself, and gives the points the difficulty earns. A screenshot
/// that shows points next to a wrong answer would be a lie about the app.
class _FakeSubmitter implements AttemptSubmitter {
  _FakeSubmitter(this.pack);

  final ContentPack pack;
  int calls = 0;

  @override
  Future<AttemptOutcome> submit({
    required String token,
    required String questionId,
    required int hintsUsed,
    int? chosenIndex,
    String? writtenAnswer,
  }) async {
    calls++;
    Question? question;
    for (final row in pack.questions) {
      if (row.id == questionId) question = row;
    }
    var right = false;
    if (question != null) {
      right = writtenAnswer != null
          ? question.acceptedAnswers.contains(writtenAnswer.trim())
          : chosenIndex == question.correctIndex;
    }
    final base = switch (question?.difficulty ?? 1) {
      1 => 10,
      2 => 15,
      _ => 20,
    };
    final points = right ? (base - (hintsUsed >= 2 ? 5 : 0)).clamp(0, base) : 0;
    return AttemptOutcome(
      saved: true,
      correct: right,
      points: points,
      duplicate: false,
      capped: false,
    );
  }
}

class _FakeLeaderboard implements LeaderboardRepository {
  @override
  Future<Leaderboard> fetch(String token) async => Leaderboard.fromRows(const [
        {
          'scope': 'grade',
          'grade': 4,
          'rank': 1,
          'student_id': 's1',
          'display_name': 'ياسين هاني',
          'points': 480
        },
        {
          'scope': 'grade',
          'grade': 4,
          'rank': 2,
          'student_id': 's2',
          'display_name': 'سلمى محمود',
          'points': 320
        },
        {
          'scope': 'grade',
          'grade': 4,
          'rank': 3,
          'student_id': 's3',
          'display_name': 'مالك إبراهيم',
          'points': 150
        },
        {
          'scope': 'grade',
          'grade': 4,
          'rank': 4,
          'student_id': 's4',
          'display_name': 'سلمى',
          'points': 90
        },
        {
          'scope': 'overall',
          'grade': 4,
          'rank': 1,
          'student_id': 's1',
          'display_name': 'ياسين هاني',
          'points': 480
        },
      ]);
}

/// The ladder's two server calls, answered the way the server would.
class _FakeLadder implements LadderRemoteDataSource {
  @override
  Future<LadderRules?> start(String token) async => const LadderRules(
        runId: 'shot-run',
        levelCount: 11,
        total: 500,
        hints: 2,
        difficulties: [1, 1, 1, 2, 2, 2, 2, 2, 3, 3, 3],
      );

  @override
  Future<LadderResult?> top({
    required String token,
    required String runId,
    required List<Map<String, dynamic>> answers,
  }) async =>
      const LadderResult(topped: true, points: 165, bonus: 500, total: 665);
}

/// نفس شكل رد `student_report`.
StudentReport _fakeReport() => StudentReport.fromJson(const {
      'overall': {
        'answered': 40,
        'correct': 30,
        'accuracy': 75,
        'points': 380,
        'days': 6,
        'hints_free': 4,
        'hints_paid': 2,
      },
      'subjects': [
        {'subject_id': 'arabic', 'answered': 25, 'correct': 20, 'accuracy': 80},
        {'subject_id': 'english', 'answered': 9, 'correct': 7, 'accuracy': 78},
        {'subject_id': 'math', 'answered': 6, 'correct': 3, 'accuracy': 50},
      ],
      'lessons': [
        {'subject_id': 'math', 'unit': '1', 'lesson': 'الكسور', 'wrong': 3},
        {
          'subject_id': 'arabic',
          'unit': '1',
          'lesson': 'الدرس الأول (الاستماع): كلّ منا له حلم',
          'wrong': 2
        },
      ],
    });

/// يدوس على حاجة، ولو كانت برّه الشاشة ينزّل الصفحة لحد ما تبان.
///
/// The home page keeps growing (goal, balance, stats, content, the three modes,
/// the characters), so a tap at a fixed position stops working the moment a
/// card above it gets taller. This scrolls to the widget instead of guessing.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    // لسه ما اتبناش (قايمة بتتبني بالتدريج): بننزل لحد ما يظهر.
    try {
      await tester.scrollUntilVisible(
        finder.first,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
    } catch (_) {
      // مش موجود في الشاشة دي خالص: بنكمل بدل ما الاختبار يقع.
    }
  }
  if (finder.evaluate().isEmpty) return;
  final screen = tester.view.physicalSize.height / tester.view.devicePixelRatio;
  final box = finder.first.evaluate().first.renderObject;
  var visible = true;
  if (box is RenderBox && box.hasSize) {
    final top = box.localToGlobal(Offset.zero).dy;
    visible = top >= 0 && top <= screen - 60;
  }
  if (!visible) {
    await tester.scrollUntilVisible(
      finder.first,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }
  await tester.tap(finder.first, warnIfMissed: false);
  await tester.pumpAndSettle();
}

/// يدوس لو العنصر موجود، ويسيب لو الشاشة مش فيها الشريط السفلي.
Future<void> _tapIf(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) return;
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

/// أيقونة الخزنة صورة، مش أيقونة من التطبيق: الاختبار مش بيحمّل الأصول لوحده،
/// فبنحمّلها قبل أي شهادة، وإلا الكارت بيطلع مربع فاضي.
Future<void> _precacheSafe(WidgetTester tester) async {
  await tester.runAsync(() async {
    await precacheImage(
      const AssetImage('assets/icon/safe.png'),
      tester.element(find.byType(Scaffold).first),
    );
  });
  await tester.pumpAndSettle();
}

Future<void> _shoot(WidgetTester tester, String path) async {
  // الجذر بالظبط: `find.byType(RepaintBoundary).first` ممكن يقع على حدود
  // جوه قايمة أو كارت، فالصورة تطلع للرئيسية وإحنا فاكرينها شاشة تانية.
  final boundary = tester.firstRenderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('shot-root')),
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
    final bundled = ContentPack.fromJson(
      jsonDecode(File('assets/content/content_pack.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    // Eleven extra choice questions at the ladder's three difficulties, under a
    // subject grade four does not study — so the subject grid, the rounds and
    // the counts on the other screens stay exactly as they are.
    final ladderQuestions = <Question>[];
    final plan = [1, 1, 1, 2, 2, 2, 2, 2, 3, 3, 3];
    for (var i = 0; i < plan.length; i++) {
      ladderQuestions.add(Question(
        id: 'ladder-shot-$i',
        subjectId: 'art',
        grade: 4,
        unit: '1',
        lesson: '1',
        difficulty: plan[i],
        prompt: 'سؤال السلم رقم ${i + 1}',
        options: const ['اختيار أ', 'اختيار ب', 'اختيار ج'],
        correctIndex: 0,
      ));
    }
    // أربع أسئلة فيها رسم، عشان «ديمو الصور» يبان في الصور. الرسم نفسه
    // من أصول التطبيق (رسمة الشخصية) — البنك الحالي مفيهوش أسئلة برسم لسه.
    for (var i = 0; i < 4; i++) {
      ladderQuestions.add(Question(
        id: 'image-shot-$i',
        subjectId: 'art',
        grade: 4,
        unit: '1',
        lesson: '1',
        difficulty: 1,
        prompt: 'إيه اللي في الرسم ده؟ (${i + 1})',
        options: const ['ولد', 'بنت', 'مدرسة'],
        correctIndex: 0,
        imagePath: 'assets/characters/roma/idle.webp',
      ));
    }
    pack = ContentPack(
      version: bundled.version,
      label: bundled.label,
      schemaVersion: bundled.schemaVersion,
      publishedAt: bundled.publishedAt,
      subjects: bundled.subjects,
      questions: [...bundled.questions, ...ladderQuestions],
      characters: bundled.characters,
    );
    const families = {
      'ReadexPro': 'assets/fonts/ReadexPro-Regular.ttf',
      'Cairo': 'assets/fonts/Cairo-Regular.ttf',
      'Tajawal': 'assets/fonts/Tajawal-Regular.ttf',
      'Roboto': 'assets/fonts/ReadexPro-Regular.ttf',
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

  /// نفس التطبيق الحقيقي بنفس الـoverrides، عشان أي اختبار يبدأ من الرئيسية.
  Widget _shotApp(
      {required KeyValueStore kv,
      required ContentPack pack,
      ThemeData? theme}) {
    return ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        fileStoreProvider.overrideWithValue(
            FileStore(directory: Directory.systemTemp.createTempSync('flow'))),
        authRepositoryProvider.overrideWithValue(_FakeAuth()),
        contentPackProvider.overrideWith((ref) async => pack),
        charactersProvider.overrideWith((ref) async => pack.characters),
        balanceRepositoryProvider.overrideWithValue(_FakeBalance()),
        presenceRepositoryProvider.overrideWithValue(_FakePresence()),
        attemptSubmitterProvider.overrideWithValue(_FakeSubmitter(pack)),
        studentReportProvider.overrideWith((ref) async => _fakeReport()),
        announcementProvider.overrideWith((ref) async => const Announcement(
              title: 'امتحان الترم قرب',
              body: 'راجع الوحدة الأولى والتانية، وخد جولة كل يوم.',
            )),
        leaderboardRepositoryProvider.overrideWithValue(_FakeLeaderboard()),
        contentRefreshProvider.overrideWith((ref) async => false),
        ladderRemoteProvider.overrideWithValue(_FakeLadder()),
        dailyGoalProvider.overrideWith((ref) async => const DailyGoal(
              day: null,
              points: 30,
              answered: 4,
              correct: 3,
              goal: 45,
              done: false,
            )),
      ],
      child: const RepaintBoundary(
        key: ValueKey('shot-root'),
        child: ExamNightApp(),
      ),
    );
  }

  testWidgets('every screen, in the order a student meets it', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    await SchoolTypeStore(kv).write(SchoolType.government);
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_shotApp(kv: kv, pack: pack));
    await tester.pumpAndSettle();
    await _precacheSafe(tester);
    await _shoot(tester, '/downloads/flow_01_home.png');
    // أوضاع اللعب تحت: جولة سريعة، السلم، تحدي اليوم.
    await tester.drag(find.byType(ListView).first, const Offset(0, -520));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/flow_01b_home_modes.png');
    await tester.drag(find.byType(ListView).first, const Offset(0, 520));
    await tester.pumpAndSettle();

    // The subjects card sits under the balance and content cards: scroll to it.
    await tester.drag(find.byType(ListView).first, const Offset(0, -420));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/flow_02_subjects.png');

    // The student picks a subject and a term; that opens the round.
    // The ladder: what it is, then a level, then the top.
    await _tap(tester, find.text('السلم'));
    await _shoot(tester, '/downloads/ladder_01_intro.png');
    await _tap(tester, find.text('ابدأ السلم'));
    await _shoot(tester, '/downloads/ladder_02_level.png');

    final ladderContainer = ProviderScope.containerOf(
      tester.element(find.text('السلم').first),
    );
    final ladder = ladderContainer.read(ladderControllerProvider.notifier);
    for (var level = 0; level < 11; level++) {
      final run = ladderContainer.read(ladderControllerProvider);
      final question = run?.current;
      if (question == null) break;
      await ladder.answer(question.correctIndex);
      await tester.pumpAndSettle();
      if (ladderContainer.read(ladderControllerProvider)?.status ==
          LadderStatus.running) {
        ladder.next();
        await tester.pumpAndSettle();
      }
    }
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/ladder_03_top.png');

    // Back out to the subjects, then a normal round.
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    await _tap(tester, find.text('الترم الأول'));
    // ديمو الصور: سؤال فيه رسم فوق النص.
    // بنستخدم _tap عشان تنزل لحد الزر لو مش مبني، مش بنستنى إنه يكون ظاهر.
    {
      await _tap(tester, find.text('ديمو الصور'));
      // تقديم الشخصية بيظهر أول مرة وبيلبس الصورة، فبنقفله الأول.
      final intro = find.text('يلا نبدأ');
      if (intro.evaluate().isNotEmpty) await _tap(tester, intro);
      await _shoot(tester, '/downloads/flow_03d_image_demo.png');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      // نرجع للبيت ونفتح جولة عادية من الأول: الديمو بيغيّر أسئلة الكنترولر.
      // بنفتحها من الكنترولر نفسه بدل ما ندوس على كارت، عشان الدوسة على
      // النص بتعتمد على مكان الكارت في السكرول.
      final appContainer = ProviderScope.containerOf(
        tester.element(find.byType(ExamNightApp)),
      );
      appContainer.read(playControllerProvider.notifier).start(
            const PlayRequest(grade: 4, subjectId: 'arabic', term: 1),
          );
      tester.state<NavigatorState>(find.byType(Navigator).first).push(
            MaterialPageRoute<void>(
              builder: (_) => const RoundScreen(subjectName: 'عربي'),
            ),
          );
      await tester.pumpAndSettle();
      // لو الجولة ما فتحتش، الاختبار يقولنا بدل ما الصور تطلع للرئيسية.
      expect(find.byType(PlayView), findsWidgets,
          reason: 'الجولة ما فتحتش بعد الديمو');
      debugPrint('DBG scaffolds=${find.byType(Scaffold).evaluate().length} '
          'counter=${find.textContaining('سؤال').evaluate().length} '
          'hello=${find.textContaining('أهلاً').evaluate().length} '
          'play=${find.byType(PlayView).evaluate().length}');
    }

    // تقديم الشخصية أول مرة (بيظهر مرة واحدة لكل شخصية).
    final intro = find.text('يلا نبدأ');
    if (intro.evaluate().isNotEmpty) {
      await _shoot(tester, '/downloads/flow_03a_character_intro.png');
      await _tap(tester, intro);
    }
    await _shoot(tester, '/downloads/flow_03_round_choice.png');
    // أعلى الجولة: اسم الوضع والحصالة (أيقونة الخزنة) في شريط واحد.
    final roundList = find.byType(Scrollable).last;
    await tester.drag(roundList, const Offset(0, 400));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/flow_03e_round_header.png');
    // وسايل المساعدة التلاتة على السؤال نفسه: شيل اتنين، تلميح، تخطي.
    final fifty = find.text('شيل اتنين');
    if (fifty.evaluate().isNotEmpty) {
      await _tap(tester, fifty);
      await _shoot(tester, '/downloads/flow_03b_fifty.png');
    }
    // التلميح الأول مجاني والتاني بـ٥، والاتنين بيظهروا فوق الاختيارات.
    final freeHint = find.text('تلميح مجاني');
    if (freeHint.evaluate().isNotEmpty) {
      await _tap(tester, freeHint);
      final paidHint = find.text('تلميح −٥');
      if (paidHint.evaluate().isNotEmpty) {
        await _tap(tester, paidHint);
      }
      await _shoot(tester, '/downloads/flow_03c_hints.png');
    }
    // Read the round from the controller: the term switch is also an ink-well,
    // so tapping "the first one" would switch terms instead of answering.
    RoundState? round() {
      // بعد آخر سؤال الشاشة بتتبدل بالشهادة، فمفيش PlayView نقرا منه.
      final view = find.byType(PlayView);
      if (view.evaluate().isEmpty) return null;
      return ProviderScope.containerOf(tester.element(view))
          .read(playControllerProvider);
    }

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
        await _tap(tester, find.text('تحقّق'));
        await _shoot(tester, '/downloads/flow_06_written_answered.png');
      } else {
        // بعد «شيل اتنين» في اختيارين مقفولين، والضغط على واحد منهم مش
        // هيعمل حاجة، فبندوس على أول اختيار لسه ظاهر.
        final hidden = state.fiftyHidden;
        final shown = [
          for (var i = 0; i < question.options.length; i++)
            if (!hidden.contains(i)) question.options[i],
        ];
        final target = shown.isEmpty ? question.options.first : shown.first;
        await _tap(tester, find.text(target));
      }
    }

    await answerOne();
    await _shoot(tester, '/downloads/flow_04_answered_wrong.png');
    final next = find.text('السؤال اللي بعده');
    await _tap(tester, next);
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
    // رسم الشخصيات في الاختبار مش بيتحمّل لوحده، فبنعمله precache قبل الشهادة.
    await tester.runAsync(() async {
      for (final id in const ['roma', 'mouka', 'salim', 'yahya']) {
        for (final mood in const [
          'idle',
          'happy',
          'sad',
          'thinking',
          'celebrating',
          'avatar',
        ]) {
          await precacheImage(
            AssetImage('assets/characters/$id/$mood.png'),
            tester.element(find.byType(PlayView)),
          );
        }
      }
    });
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/flow_08_round_end.png');

    // جولة تانية كلها صح: الشهادة بعبارة أعلى والكونفيتي (الدقة ٦٠٪ أو أكتر).
    final restart = find.text('من الأول');
    if (restart.evaluate().isNotEmpty) {
      await _tap(tester, restart);
      for (int i = 0; i < 14; i++) {
        if (round()?.isFinished ?? true) break;
        final question = round()?.current;
        if (question != null && question.kind == QuestionKind.written) {
          // سؤال مكتوب: بنكتب إجابة، والسيرفر هو اللي بيقول صح ولا غلط.
          await answerOne();
        } else if (question != null) {
          final right = question.options[question.correctIndex];
          final target = find.text(right);
          if (target.evaluate().isNotEmpty) {
            await _tap(tester, target);
          }
        }
        final ahead = find.text('السؤال اللي بعده');
        if (ahead.evaluate().isNotEmpty) {
          await _tap(tester, ahead);
        }
      }
      final done = find.text('خلصت الجولة');
      if (done.evaluate().isNotEmpty) {
        await _tap(tester, done);
      }
      // نص ثانية وسط النزول، عشان الكونفيتي يبان في الصورة.
      await tester.pump(const Duration(milliseconds: 600));
      await _shoot(tester, '/downloads/flow_08b_confetti.png');
    }

    // هنا الشهادة اتقفلت: باقي التبويبات في اختبار تاني بيبدأ من الرئيسية،
    // عشان الجولة بتتفتح مرة من الكنترولر ومرة من الكارت والرجوع بالسكوب مش
    // مضمون.
    // No dashboard in the student app: this is the end of the student's walk.

    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('the tabs, the report and the settings', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    await SchoolTypeStore(kv).write(SchoolType.government);
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_shotApp(kv: kv, pack: pack));
    await tester.pumpAndSettle();

    await _precacheSafe(tester);
    // تبويب الصدارة.
    await _tap(tester, find.byIcon(Icons.leaderboard_outlined));
    await _shoot(tester, '/downloads/flow_09_leaderboard.png');

    // تبويب الشخصيات (نفس معرض الشخصيات في التطبيق).
    await _tap(tester, find.byIcon(Icons.emoji_people_outlined));
    await tester.runAsync(() async {
      for (final id in const ['roma', 'mouka', 'salim', 'yahya']) {
        for (final mood in const [
          'idle',
          'happy',
          'wave',
          'sad',
          'thinking',
          'celebrating',
          'avatar',
        ]) {
          await precacheImage(
            AssetImage('assets/characters/$id/$mood.png'),
            tester.element(find.byType(NavigationBar)),
          );
        }
      }
    });
    // صور الشخصيات بتحتاج وقت حقيقي عشان تتحمّل من الـbundle (الـfake clock
    // مابيحرّكش الـI/O)، فبنفتح نافذة real-time وبعدها بنبني تاني.
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/flow_10_characters.png');

    // تبويب «أنا»: صورة الشخصية اللي اختارها واسمه.
    await _tap(tester, find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/flow_11_me.png');

    // تقرير الأداء من نفس التبويب.
    final report = find.text('تقرير الأداء');
    if (report.evaluate().isNotEmpty) {
      await _tap(tester, report);
      await _shoot(tester, '/downloads/flow_12_report.png');
      await tester.drag(find.byType(ListView).first, const Offset(0, -700));
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/flow_12b_report_bottom.png');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
    }

    // الرئيسية: «مين معاك دلوقتي» وزر «يلا نلعب» ومعرض الشخصيات.
    await _tap(tester, find.byIcon(Icons.play_circle_outline));
    if (find.byType(ListView).evaluate().isNotEmpty) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -640));
      await tester.pumpAndSettle();
    }
    await _shoot(tester, '/downloads/flow_01d_presence.png');

    // وتحت: «إحصائياتك» (عدد الجولات والأسئلة والدقة).
    if (find.byType(ListView).evaluate().isNotEmpty) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -560));
      await tester.pumpAndSettle();
    }
    await _shoot(tester, '/downloads/flow_01c_home_stats.png');

    // الإعدادات من هيدر الرئيسية.
    if (find.byType(ListView).evaluate().isNotEmpty) {
      await tester.drag(find.byType(ListView).first, const Offset(0, 1200));
      await tester.pumpAndSettle();
    }
    final settings = find.byIcon(Icons.settings_outlined);
    if (settings.evaluate().isNotEmpty) {
      await _tap(tester, settings);
      await _shoot(tester, '/downloads/flow_16_settings.png');
      final backup = find.text('النسخة الاحتياطية');
      if (backup.evaluate().isNotEmpty) {
        await _tap(tester, backup);
        await _shoot(tester, '/downloads/flow_17_backup.png');
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pumpAndSettle();
      }
    }

    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('a language school on the starter pack: both notices',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    await SchoolTypeStore(kv).write(SchoolType.language);
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        fileStoreProvider.overrideWithValue(
            FileStore(directory: Directory.systemTemp.createTempSync('lang'))),
        authRepositoryProvider.overrideWithValue(_FakeAuth()),
        contentPackProvider.overrideWith((ref) async => pack),
        charactersProvider.overrideWith((ref) async => pack.characters),
        balanceRepositoryProvider.overrideWithValue(_FakeBalance()),
        presenceRepositoryProvider.overrideWithValue(_FakePresence()),
        attemptSubmitterProvider.overrideWithValue(_FakeSubmitter(pack)),
        // تقرير الأداء بييجي من السيرفر؛ الصورة بتاخد نفس الشكل اللي بيرجعه.
        studentReportProvider.overrideWith((ref) async => _fakeReport()),
        announcementProvider.overrideWith((ref) async => const Announcement(
              title: 'امتحان الترم قرب',
              body: 'راجع الوحدة الأولى والتانية، وخد جولة كل يوم.',
            )),
        leaderboardRepositoryProvider.overrideWithValue(_FakeLeaderboard()),
        contentRefreshProvider.overrideWith((ref) async => false),
        // Today's points come from the server in the real app; the harness says
        // what the server would have said.
        ladderRemoteProvider.overrideWithValue(_FakeLadder()),
        dailyGoalProvider.overrideWith((ref) async => const DailyGoal(
              day: null,
              points: 30,
              answered: 4,
              correct: 3,
              goal: 45,
              done: false,
            )),
      ],
      child: const RepaintBoundary(
        key: ValueKey('shot-root'),
        child: ExamNightApp(),
      ),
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
      child: const RepaintBoundary(
        key: ValueKey('shot-root'),
        child: ExamNightApp(),
      ),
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

  testWidgets('the door in the dark', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    await SettingsStore(kv).setThemeMode('dark');
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        authRepositoryProvider.overrideWithValue(_RejectingAuth()),
      ],
      child: const RepaintBoundary(
        key: ValueKey('shot-root'),
        child: ExamNightApp(),
      ),
    ));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/dark_00_login.png');
  }, timeout: const Timeout(Duration(minutes: 2)));

  // نفس الرحلة على الوضعين (لايت ودارك): أي شاشة رئيسية لازم تتصوّر في
  // الاتنين، عشان ما يبقاش في بند اتشاف في وضع واحد بس.
  for (final mode in const ['light', 'dark'])
    testWidgets('the main screens in the $mode', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final kv = await KeyValueStore.open();
      await SchoolTypeStore(kv).write(SchoolType.government);
      // الوضع بيتحفظ مع إعدادات الطالب، فبنكتبه قبل ما التطبيق يقوم.
      await SettingsStore(kv).setThemeMode(mode);
      tester.view.physicalSize = const Size(1170, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_shotApp(kv: kv, pack: pack));
      await tester.pumpAndSettle();
      await _precacheSafe(tester);
      await _shoot(tester, '/downloads/${mode}_01_home.png');

      await _tap(tester, find.byIcon(Icons.leaderboard_outlined));
      await _shoot(tester, '/downloads/${mode}_02_leaderboard.png');

      await _tap(tester, find.byIcon(Icons.emoji_people_outlined));
      await tester.runAsync(() async {
        for (final id in const ['roma', 'mouka', 'salim', 'yahya']) {
          for (final mood in const [
            'idle',
            'happy',
            'sad',
            'thinking',
            'celebrating',
            'avatar',
          ]) {
            await precacheImage(
              AssetImage('assets/characters/$id/$mood.png'),
              tester.element(find.byType(NavigationBar)),
            );
          }
        }
      });
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 600)));
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/${mode}_03_characters.png');
      // باقي الشخصيات تحت: بننزل لقائمة الكروت ونصوّرها برضه.
      await tester.drag(find.byType(ListView).last, const Offset(0, -430));
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/${mode}_03b_characters_more.png');

      await _tap(tester, find.byIcon(Icons.person_outline));
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/${mode}_04_me.png');

      await _tap(tester, find.byIcon(Icons.play_circle_outline));
      // شاشة الجولة: بنفتحها من الكنترولر بدل ما ندوس على كارت، عشان الدوسة
      // بتعتمد على مكان الكارت في السكرول.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ExamNightApp)),
      );
      container.read(playControllerProvider.notifier).start(
            const PlayRequest(grade: 4, subjectId: 'arabic', term: 1),
          );
      tester.state<NavigatorState>(find.byType(Navigator).first).push(
            MaterialPageRoute<void>(
              builder: (_) => const RoundScreen(subjectName: 'عربي'),
            ),
          );
      await tester.pumpAndSettle();
      final intro = find.text('يلا نبدأ');
      if (intro.evaluate().isNotEmpty) {
        await _tap(tester, intro);
      }
      await _shoot(tester, '/downloads/${mode}_06_round.png');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();

      final settings = find.byIcon(Icons.settings_outlined);
      if (settings.evaluate().isNotEmpty) {
        await _tap(tester, settings);
        await _shoot(tester, '/downloads/${mode}_05_settings.png');
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pumpAndSettle();
      }

      // تقرير الأداء: نفس الشاشة في الوضعين، عشان مفيش شاشة تتشاف في وضع
      // واحد بس.
      await _tap(tester, find.byIcon(Icons.person_outline));
      await tester.pumpAndSettle();
      final reportRow = find.text('تقرير الأداء');
      if (reportRow.evaluate().isNotEmpty) {
        await _tap(tester, reportRow);
        await _shoot(tester, '/downloads/${mode}_07_report.png');
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pumpAndSettle();
      }

      // السلم: المقدمة، وبعدها مستوى فيه أسئلة وإجابات ملوّنة.
      await _tap(tester, find.byIcon(Icons.play_circle_outline));
      await tester.pumpAndSettle();
      final ladderEntry = find.text('السلم');
      if (ladderEntry.evaluate().isNotEmpty) {
        await _tap(tester, ladderEntry);
        await _shoot(tester, '/downloads/${mode}_08_ladder.png');
        final ladderStart = find.text('ابدأ السلم');
        if (ladderStart.evaluate().isNotEmpty) {
          await _tap(tester, ladderStart);
          await _shoot(tester, '/downloads/${mode}_08b_ladder_level.png');
        }
      }
      expect(tester.takeException(), isNull);
    }, timeout: const Timeout(Duration(minutes: 5)));

  // كروت الشخصيات كلها في صورة واحدة: شاشة أطول عشان الأربعة يبانوا مع بعض،
  // ونقدر نحكم على القص من غير سكرول.
  for (final mode in const ['light', 'dark'])
    testWidgets('all four character cards in the $mode', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final kv = await KeyValueStore.open();
      await SchoolTypeStore(kv).write(SchoolType.government);
      await SettingsStore(kv).setThemeMode(mode);
      tester.view.physicalSize = const Size(1170, 3900);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_shotApp(kv: kv, pack: pack));
      await tester.pumpAndSettle();
      await _precacheSafe(tester);
      await _tap(tester, find.byIcon(Icons.emoji_people_outlined));
      await tester.runAsync(() async {
        for (final id in const ['roma', 'mouka', 'salim', 'yahya']) {
          for (final mood in const [
            'idle',
            'happy',
            'sad',
            'thinking',
            'celebrating',
            'avatar',
          ]) {
            await precacheImage(
              AssetImage('assets/characters/$id/$mood.png'),
              tester.element(find.byType(NavigationBar)),
            );
          }
        }
      });
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 600)));
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/cards_$mode.png');
      expect(tester.takeException(), isNull);
    }, timeout: const Timeout(Duration(minutes: 5)));
}

/// Refuses the login the way the server does, so the screen can be seen saying
/// so.
class _RejectingAuth implements AuthRepository {
  @override
  Future<StudentSession?> restoreSession() async => null;
  @override
  Future<StudentSession> signUp({
    required String name,
    required String password,
    required int grade,
    required String schoolType,
  }) async =>
      throw const AppFailure(FailureCode.invalidCredentials);
  @override
  Future<StudentSession> signIn({
    required String name,
    required String loginNo,
    required String password,
  }) async =>
      throw const AppFailure(FailureCode.invalidCredentials);
  @override
  Future<StudentAccount> myAccount(String token) async =>
      throw const AppFailure(FailureCode.invalidCredentials);
  @override
  Future<void> changePassword({
    required String token,
    required String oldPassword,
    required String newPassword,
  }) async =>
      throw const AppFailure(FailureCode.invalidCredentials);
  @override
  Future<StudentSession> updateName({
    required StudentSession session,
    required String name,
  }) async =>
      throw const AppFailure(FailureCode.invalidCredentials);
  @override
  Future<void> signOut() async {}
}
