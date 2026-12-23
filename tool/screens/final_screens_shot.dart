// صور الشاشات اللي ما اتفحصتش بالطالب التجريبي + صور ميزة التحديث.
//
//   flutter test tool/screens/final_screens_shot.dart
//
// بتتحفظ في /downloads/final_*.png و /downloads/update_*.png — كل واحدة لايت
// وغامق. الشاشات دي بتتقري من نفس الودجت الحقيقية اللي الطالب بيشوفها؛
// اللي متبدّل بس الشبكة (السيرفر والرصيد)، زي أي تست تاني في المشروع.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/l10n/strings.dart';
import 'package:exam_night/core/storage/file_store.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/features/auth/domain/auth_repository.dart';
import 'package:exam_night/features/auth/domain/student_account.dart';
import 'package:exam_night/features/auth/domain/student_session.dart';
import 'package:exam_night/features/balance/domain/balance_repository.dart';
import 'package:exam_night/features/balance/domain/student_balance.dart';
import 'package:exam_night/features/balance/presentation/balance_card.dart';
import 'package:exam_night/features/balance/presentation/balance_controller.dart';
import 'package:exam_night/features/characters/domain/character.dart';
import 'package:exam_night/features/announcement/domain/announcement.dart';
import 'package:exam_night/features/announcement/presentation/announcement_controller.dart';
import 'package:exam_night/features/characters/presentation/character_intro.dart';
import 'package:exam_night/features/honour/domain/honour_entry.dart';
import 'package:exam_night/features/honour/presentation/honour_controller.dart';
import 'package:exam_night/features/presence/presentation/presence_controller.dart';
import 'package:exam_night/features/characters/presentation/characters_controller.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/content/presentation/content_pack_controller.dart';
import 'package:exam_night/features/goal/domain/daily_goal.dart';
import 'package:exam_night/features/goal/presentation/daily_goal_controller.dart';
import 'package:exam_night/features/home/presentation/home_screen.dart';
import 'package:exam_night/features/mistakes/data/mistake_store.dart';
import 'package:exam_night/features/mistakes/domain/mistake.dart';
import 'package:exam_night/features/play/domain/round_state.dart';
import 'package:exam_night/features/play/presentation/play_controller.dart';
import 'package:exam_night/features/play/presentation/round_screen.dart';
import 'package:exam_night/features/presence/domain/presence_repository.dart';
import 'package:exam_night/features/presence/domain/presence_snapshot.dart';
import 'package:exam_night/features/stats/data/stats_store.dart';
import 'package:exam_night/features/report/domain/student_report.dart';
import 'package:exam_night/features/report/presentation/report_controller.dart';
import 'package:exam_night/features/report/presentation/report_screen.dart';
import 'package:exam_night/features/settings/presentation/settings_screen.dart';
import 'package:exam_night/features/update/data/apk_installer.dart';
import 'package:exam_night/features/update/data/app_version_reader.dart';
import 'package:exam_night/features/update/data/update_downloader.dart';
import 'package:exam_night/features/update/data/update_remote_data_source.dart';
import 'package:exam_night/features/update/data/update_store.dart';
import 'package:exam_night/features/update/domain/app_release.dart';
import 'package:exam_night/features/update/presentation/update_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ============================ بدائل الشبكة ============================

class _ShotAuth implements AuthRepository {
  @override
  Future<StudentSession?> restoreSession() async => session;
  @override
  Future<StudentSession> signUp({
    required String name,
    required String password,
    required int grade,
    required String schoolType,
  }) async =>
      session;
  @override
  Future<StudentSession> signIn({
    required String name,
    required String loginNo,
    required String password,
  }) async =>
      session;
  @override
  Future<StudentAccount> myAccount(String token) async => const StudentAccount(
        displayName: 'طالب تجربة',
        grade: 5,
        loginNo: '64',
        schoolType: 'government',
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
      session.copyWith(displayName: name);
  @override
  Future<void> signOut() async {}

  /// نفس الطالب التجريبي اللي اتعمل على السيرفر (صف ٥).
  static final StudentSession session = StudentSession(
    token: 'shot-token',
    studentId: 'cc3d497b-db49-49de-a410-524a01d06c58',
    displayName: 'طالب تجربة',
    grade: 5,
    loginNo: '64',
    schoolType: 'government',
    signedInAt: DateTime.utc(2026, 12, 23),
  );
}

class _FakeBalance implements BalanceRepository {
  @override
  Future<StudentBalance?> localBalance(int grade) async => _row();
  @override
  Future<StudentBalance> applyDelta(int grade, int delta) async => _row();
  @override
  Future<StudentBalance?> refresh(int grade, String token) async => _row();
  @override
  Future<void> sync(String token) async {}
  StudentBalance _row() => StudentBalance(
      grade: 5, balance: 340, updatedAt: DateTime.utc(2026, 12, 23, 20, 55));
}

/// رصيد الطالب التجريبي زي ما السيرفر رجّعه (٣٤٠ جنيه).
///
/// بنحطه في الكنترولر على طول لأن الكنترولر الحقيقي بيقرا الجلسة أول ما يتعمل،
/// وفي اللقطة الجلسة بتترجع بعد كده بس — فبيفضل صفر من غير كده.
class _ShotBalance extends BalanceController {
  _ShotBalance(super.ref) {
    state = StudentBalance(
      grade: 5,
      balance: 340,
      updatedAt: DateTime.utc(2026, 12, 23, 20, 55),
    );
  }
}

class _FakePresence implements PresenceRepository {
  @override
  Stream<PresenceSnapshot> watch({
    required String token,
    required String studentId,
    required String displayName,
    required int grade,
  }) =>
      Stream<PresenceSnapshot>.value(PresenceSnapshot(
        online: const [
          OnlineStudent(
              studentId: 'cc3d497b', displayName: 'طالب تجربة', grade: 5),
          OnlineStudent(studentId: 's2', displayName: 'يوسف', grade: 5),
        ],
        source: PresenceSource.heartbeat,
        updatedAt: DateTime(2026, 12, 23, 20, 58),
      ));

  @override
  Future<void> stop() async {}
}

/// تقرير ولي الأمر: أرقام من السيرفر (مش مجموع على الموبايل).
final _report = StudentReport.fromJson(const {
  'overall': {
    'answered': 46,
    'correct': 33,
    'accuracy': 72,
    'points': 330,
    'days': 4,
    'hints_free': 6,
    'hints_paid': 1,
  },
  'subjects': [
    {'subject_id': 'arabic', 'answered': 14, 'correct': 11, 'accuracy': 79},
    {'subject_id': 'math', 'answered': 12, 'correct': 7, 'accuracy': 58},
    {'subject_id': 'english', 'answered': 10, 'correct': 8, 'accuracy': 80},
    {
      'subject_id': 'islamic_religion',
      'answered': 10,
      'correct': 7,
      'accuracy': 70,
    },
  ],
  'lessons': [
    {'subject_id': 'math', 'unit': 'الوحدة ٢', 'lesson': 'الكسور', 'wrong': 3},
    {'subject_id': 'arabic', 'unit': 'الوحدة ١', 'lesson': 'المفعول به', 'wrong': 2},
  ],
});

/// الأخطاء المحفوظة على الموبايل — نفس اللي «راجع أخطائي» بيبني منها الجولة.
List<Mistake> _mistakes(ContentPack pack) {
  final wrong = pack.questions
      .where((q) => q.kind == QuestionKind.choice && q.options.length >= 2)
      .take(3)
      .toList();
  return [
    for (final q in wrong)
      Mistake(
        questionId: q.id,
        subjectId: q.subjectId,
        grade: q.grade,
        times: 1,
        lastWrongAt: DateTime.utc(2026, 12, 23, 20, 30),
      ),
  ];
}

// ============================ التحديث ============================

class _ShotRemote implements UpdateRemoteDataSource {
  _ShotRemote(this.release);
  final AppRelease release;
  @override
  Future<AppRelease?> fetchLatest() async => release;
}

class _ShotVersion implements AppVersionReader {
  @override
  Future<AppVersion> current() async => const AppVersion('0.3.6+9', 9);
}

class _ShotDownloader implements UpdateDownloader {
  final _done = Completer<void>();
  bool finish = false;

  /// بتخلّي التنزيل يكمّل، عشان ما يفضلش معلّق بعد الصورة.
  void release() {
    if (!_done.isCompleted) _done.complete();
  }

  @override
  Future<void> download(
    Uri url,
    File target, {
    void Function(int received, int total)? onProgress,
  }) async {
    onProgress?.call(38, 100);
    if (!finish) await _done.future;
    await target.writeAsBytes(const [1, 2, 3]);
    onProgress?.call(100, 100);
  }
}

class _ShotInstaller implements ApkInstaller {
  @override
  Future<bool> install(File apk) async => true;
  @override
  Future<bool> openInBrowser(Uri url) async => true;
}

/// كلاس صغير بيسمح للقطة تفتح جولة على حالة جاهزة (مراجعة أخطاء أو شهادة).
class _ShotPlay extends PlayController {
  _ShotPlay(super.ref);
  void show(RoundState round) => state = round;
}

Future<void> _shoot(WidgetTester tester, String path) async {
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

  /// نفس الباقة بس معلّمة إنها نزلت كاملة — اللي الطالب بيشوفه لما النت شغال
  /// والبيانات موجودة: سطر أخضر، مفيش شريط أحمر.
  late ContentPack fullPack;
  late List<Mistake> mistakes;

  setUpAll(() async {
    pack = ContentPack.fromJson(
      jsonDecode(File('assets/content/content_pack.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    fullPack = ContentPack(
      version: pack.version,
      label: 'كل الأسئلة على الموبايل',
      schemaVersion: pack.schemaVersion,
      publishedAt: pack.publishedAt,
      subjects: pack.subjects,
      questions: pack.questions,
      characters: pack.characters,
      grade: pack.grade,
      downloaded: true,
    );
    mistakes = _mistakes(pack);
    for (final entry in {
      'ReadexPro': 'assets/fonts/ReadexPro-Regular.ttf',
      'Cairo': 'assets/fonts/Cairo-Regular.ttf',
      'Tajawal': 'assets/fonts/Tajawal-Regular.ttf',
      'Roboto': 'assets/fonts/ReadexPro-Regular.ttf',
      'MaterialIcons':
          '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      // الإيموجي: في اللقطة بس، عشان 👋 و🎄 ما يطلعوش مربعات. على الموبايل
      // خط الإيموجي بتاع النظام بيشتغل من نفسه.
      'NotoColorEmoji': '/usr/lib/firefox-esr/fonts/TwemojiMozilla.ttf',
    }.entries) {
      final file = File(entry.value);
      if (!file.existsSync()) continue;
      final loader = FontLoader(entry.key)
        ..addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)));
      // الإيموجي كمان جوه نفس العيلة: أي حرف مش في الخط الأساسي بيتاخد من
      // هنا، بدل ما يطلع مربع.
      final emoji = File('/usr/lib/firefox-esr/fonts/TwemojiMozilla.ttf');
      if (emoji.existsSync() && entry.key != 'MaterialIcons') {
        loader.addFont(
            Future.value(ByteData.view(emoji.readAsBytesSync().buffer)));
      }
      await loader.load();
    }
  });

  Future<void> pump(
    WidgetTester tester,
    ThemeData theme,
    Widget home, {
    List<Override> extra = const [],
    String out = '',
    bool settle = true,
    double width = 390,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    // أخطاء حقيقية على الموبايل، عشان كارت «راجع أخطائي» يبقى فيه رقم.
    final mistakeStore = MistakeStore(kv);
    for (final mistake in mistakes) {
      await mistakeStore.add(mistake);
    }
    // الشخصيات اتعرّفت خلاص، عشان كارت «أهلاً أنا…» ما يغطيش الجولة.
    final intro = CharacterIntro(kv);
    for (final character in pack.characters) {
      await intro.markSeen(character.id);
    }
    // أرقام الموبايل: جولات سابقة وأفضل حصالة، عشان التقرير ما يبانش أصفار.
    final stats = StatsStore(kv);
    for (var i = 0; i < 6; i++) {
      await stats.afterRound(answered: 8, correct: 5, purse: 40 + i * 50);
    }
    tester.view.physicalSize = Size(width * 3, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        fileStoreProvider.overrideWithValue(
            FileStore(directory: Directory.systemTemp.createTempSync('fs'))),
        authRepositoryProvider.overrideWithValue(_ShotAuth()),
        balanceRepositoryProvider.overrideWithValue(_FakeBalance()),
        balanceControllerProvider.overrideWith((ref) => _ShotBalance(ref)),
        presenceRepositoryProvider.overrideWithValue(_FakePresence()),
        contentPackProvider.overrideWith((ref) async => pack),
        // التحديث الصامت للمحتوى مش موضوع الصور، ومن غير نت بيسيب شريط أحمر
        // مش بتاع الشاشة اللي بنصورها.
        contentRefreshProvider.overrideWith((ref) async => false),
        charactersProvider.overrideWith((ref) async => pack.characters),
        studentReportProvider.overrideWith((ref) async => _report),
        // إعلان زي اللي عماد كتبه في الداشبورد بالحرف.
        announcementProvider.overrideWith((ref) async => const Announcement(
              title: 'مرحبا 👋',
              body: 'Hero_Smart 🎄',
            )),
        // تكريم الطالب التجريبي نفسه (زي اللي المدرّس بيديه من الداشبورد).
        honourForCardProvider.overrideWith((ref) async => HonourForCard(
              mine: HonourEntry(
                entryId: 'shot-honour',
                studentId: 'cc3d497b',
                displayName: 'طالب تجربة',
                grade: 5,
                achievement: 'أتقن الكسور في تحدي الأسبوع',
                kind: 'achievement',
                earnedAt: DateTime.utc(2026, 12, 23, 19, 44),
                expiresAt: DateTime.utc(2026, 12, 30, 19, 44),
                photoStatus: 'none',
              ),
              classmates: const [],
            )),
        // أونلاين من صفوف مختلفة — ده اللي كان مستحيل يظهر قبل التعديل.
        presenceProvider.overrideWith((ref) => Stream<PresenceSnapshot>.value(
              PresenceSnapshot(
                online: const [
                  OnlineStudent(studentId: 'a', displayName: 'يوسف', grade: 5),
                  OnlineStudent(studentId: 'b', displayName: 'مريم', grade: 2),
                  OnlineStudent(studentId: 'c', displayName: 'خالد', grade: 6),
                  OnlineStudent(studentId: 'd', displayName: 'سلمى', grade: 1),
                ],
                source: PresenceSource.heartbeat,
                updatedAt: DateTime(2026, 12, 23, 22),
              ),
            )),
        dailyGoalProvider.overrideWith((ref) async => DailyGoal.fromJson(const {
              'day': '2026-12-23',
              'points': 45,
              'answered': 6,
              'correct': 4,
              'goal': 15,
              'done': false,
            })),
        ...extra,
      ],
      child: RepaintBoundary(
        key: const ValueKey('shot-root'),
        child: MaterialApp(
          theme: theme,
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: home,
        ),
      ),
    ));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
    }

    final context = tester.element(find.byType(Scaffold).first);
    await tester.runAsync(() async {
      for (final c in pack.characters) {
        await precacheImage(AssetImage(c.avatarPath), context);
        await precacheImage(AssetImage(c.artFor(CharacterMood.idle)), context);
      }
    });
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(milliseconds: 250));
    }
    if (out.isNotEmpty) await _shoot(tester, out);
  }

  /// جولة من الأخطاء المحفوظة، أو جولة خلصت (الشهادة).
  RoundState reviewRound() {
    final byId = {for (final q in pack.questions) q.id: q};
    final questions = [
      for (final m in mistakes)
        if (byId[m.questionId] != null) byId[m.questionId]!,
    ];
    return RoundState(
      questions: questions,
      term: questions.first.term,
      mode: RoundMode.mistakes,
    );
  }

  RoundState finishedRound() {
    final questions = pack.questions
        .where((q) => q.kind == QuestionKind.choice && q.options.length >= 2)
        .take(10)
        .toList();
    return RoundState(
      questions: questions,
      term: questions.first.term,
      index: questions.length,
      correct: 8,
      earned: 8,
      answered: questions.length,
    );
  }

  List<Override> playOverride(RoundState round) => [
        playControllerProvider
            .overrideWith((ref) => _ShotPlay(ref)..show(round)),
      ];

  for (final entry in {
    'light': AppTheme.light(),
    'dark': AppTheme.dark(),
  }.entries) {
    final mode = entry.key;
    final theme = entry.value;

    // ------------------------------------------------ تقرير ولي الأمر
    testWidgets('report $mode', (tester) async {
      await pump(tester, theme, const ReportScreen(),
          out: '/downloads/final_report_$mode.png');
    });

    // ------------------------------------------------ الأخطاء: كارت المراجعة
    testWidgets('report mistakes $mode', (tester) async {
      await pump(tester, theme, const ReportScreen());
      await tester.scrollUntilVisible(
        find.textContaining(Strings.reportSavedMistakes),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/final_mistakes_$mode.png');
    });

    // ------------------------------------------------ جولة مراجعة الأخطاء
    testWidgets('mistakes round $mode', (tester) async {
      await pump(
        tester,
        theme,
        const RoundScreen(subjectName: 'مراجعة الأخطاء'),
        extra: playOverride(reviewRound()),
        out: '/downloads/final_review_round_$mode.png',
      );
    });

    // ------------------------------------------------ الشهادة
    testWidgets('certificate $mode', (tester) async {
      await pump(
        tester,
        theme,
        const RoundScreen(subjectName: 'رياضيات'),
        extra: playOverride(finishedRound()),
        out: '/downloads/final_certificate_$mode.png',
      );
    });

    // ------------------------------------------------ الحصالة
    //
    // بتتصور من الرئيسية، مش لوحدها: كارت الحصالة بيقرا رصيد الطالب بعد ما
    // الجلسة تترجع، فلو بنيناه لوحده بيبان صفر — وده مش اللي الطالب بيشوفه.
    testWidgets('purse $mode', (tester) async {
      await pump(tester, theme, const HomeScreen());
      await tester.scrollUntilVisible(
        find.byType(BalanceCard),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/final_purse_$mode.png');
    });
  }

  // ------------------------------------------------ ميزة التحديث
  final release = AppRelease(
    versionName: '0.3.7-10',
    versionCode: 10,
    downloadUrl:
        'https://github.com/emadelrefayy/the-tutor-downloads/releases/download/v0.3.7-10/the-tutor-0.3.7+10.apk',
    sizeBytes: 19900000,
    notes: 'استبعاد الأسئلة الكتابية من السيشن',
  );

  Future<(UpdateController, _ShotDownloader)> updateController({
    bool downloaded = false,
    bool downloading = false,
  }) async {
    final kv = await KeyValueStore.open();
    final downloader = _ShotDownloader();
    final controller = UpdateController(
      remote: _ShotRemote(release),
      store: UpdateStore(kv),
      downloader: downloader,
      versionReader: _ShotVersion(),
      installer: _ShotInstaller(),
      cacheDir: () async => Directory.systemTemp.createTempSync('upd'),
      now: () => DateTime.utc(2026, 12, 23, 21),
    );
    await controller.checkNow();
    if (downloading) {
      // بنسيب التنزيل شغال عند ٣٨٪ عشان الصورة تبان وسط التنزيل.
      unawaited(controller.download());
    } else if (downloaded) {
      downloader.finish = true;
      await controller.download();
    }
    return (controller, downloader);
  }

  for (final entry in {
    'light': AppTheme.light(),
    'dark': AppTheme.dark(),
  }.entries) {
    final mode = entry.key;
    final theme = entry.value;

    testWidgets('settings update card $mode', (tester) async {
      final (controller, _) = await updateController();
      await pump(
        tester,
        theme,
        const SettingsScreen(),
        extra: [updateControllerProvider.overrideWith((ref) => controller)],
      );
      await tester.scrollUntilVisible(
        find.text(Strings.updateTitle),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/update_card_$mode.png');
    });

    testWidgets('home update banner $mode', (tester) async {
      final (controller, _) = await updateController();
      await pump(
        tester,
        theme,
        const HomeScreen(),
        extra: [updateControllerProvider.overrideWith((ref) => controller)],
      );
      await tester.scrollUntilVisible(
        find.text(Strings.updateBannerTitle),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/update_banner_$mode.png');
    });
  }

  for (final entry in {
    'light': AppTheme.light(),
    'dark': AppTheme.dark(),
  }.entries) {
    final mode = entry.key;
    final theme = entry.value;

    testWidgets('home new top $mode', (tester) async {
      await pump(
        tester,
        theme,
        const HomeScreen(),
        out: '/downloads/home_new_top_$mode.png',
      );
    });

    testWidgets('home new order $mode', (tester) async {
      await pump(tester, theme, const HomeScreen());
      await tester.scrollUntilVisible(
        find.text(Strings.studyPlanButton),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/home_new_mid_$mode.png');
    });

    testWidgets('home new bottom $mode', (tester) async {
      await pump(tester, theme, const HomeScreen());
      await tester.scrollUntilVisible(
        find.text(Strings.playNow),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/home_new_bottom_$mode.png');
    });
  }

  testWidgets('update dialog and download dark', (tester) async {
    final (controller, _) = await updateController();
    await pump(
      tester,
      AppTheme.dark(),
      const SettingsScreen(),
      extra: [updateControllerProvider.overrideWith((ref) => controller)],
    );
    await tester.scrollUntilVisible(
      find.text(Strings.updateTitle),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.updateDownload));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/update_dialog_dark.png');
  });

  for (final width in [390.0, 360.0]) {
    testWidgets('update downloading dark @$width', (tester) async {
      final (controller, downloader) =
          await updateController(downloading: true);
      addTearDown(downloader.release);
      await pump(
        tester,
        AppTheme.dark(),
        const SettingsScreen(),
        extra: [updateControllerProvider.overrideWith((ref) => controller)],
        width: width,
      );
      await tester.scrollUntilVisible(
        find.text(Strings.updateTitle),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await _shoot(
        tester,
        width == 390.0
            ? '/downloads/update_downloading_dark.png'
            : '/downloads/update_downloading_360.png',
      );
    });
  }

  // الرئيسية بالباقة الكاملة + تحديث متاح: شريط التحديث فوق، وسطر «محتواك
  // كامل» تحت، ومفيش شريط أحمر.
  testWidgets('home content card dark', (tester) async {
    final (controller, _) = await updateController();
    await pump(
      tester,
      AppTheme.dark(),
      const HomeScreen(),
      extra: [
        updateControllerProvider.overrideWith((ref) => controller),
        contentPackProvider.overrideWith((ref) async => fullPack),
      ],
    );
    await tester.scrollUntilVisible(
      find.text(Strings.contentTitle),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/update_home_content_dark.png');
  });

  testWidgets('home full content dark', (tester) async {
    final (controller, _) = await updateController();
    await pump(
      tester,
      AppTheme.dark(),
      const HomeScreen(),
      extra: [
        updateControllerProvider.overrideWith((ref) => controller),
        contentPackProvider.overrideWith((ref) async => fullPack),
      ],
      out: '/downloads/update_home_full_dark.png',
    );
  });
}
