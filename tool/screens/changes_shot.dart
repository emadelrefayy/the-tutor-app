// صور الشاشات اللي اتغيّرت في دفعة تعديلات عماد (٢٢/١٢/٢٠٢٦).
//
//   flutter test tool/screens/changes_shot.dart
//
// الصور بتتحفظ في /downloads/changes_*.png — كل شاشة فاتح وغامق.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/l10n/strings.dart';
import 'package:exam_night/core/storage/file_store.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/core/ui/badge_icon.dart';
import 'package:exam_night/features/auth/domain/auth_repository.dart';
import 'package:exam_night/features/auth/domain/student_account.dart';
import 'package:exam_night/features/auth/domain/student_session.dart';
import 'package:exam_night/features/balance/domain/balance_repository.dart';
import 'package:exam_night/features/balance/domain/student_balance.dart';
import 'package:exam_night/features/balance/presentation/purse_icon.dart';
import 'package:exam_night/features/characters/domain/character.dart';
import 'package:exam_night/features/characters/presentation/characters_controller.dart';
import 'package:exam_night/features/characters/presentation/characters_strip_card.dart';
import 'package:exam_night/features/leaderboard/domain/leaderboard.dart';
import 'package:exam_night/features/leaderboard/domain/leaderboard_repository.dart';
import 'package:exam_night/features/leaderboard/presentation/leaderboard_screen.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/content/presentation/grade_screen.dart';
import 'package:exam_night/core/errors/app_failure.dart';
import 'package:exam_night/features/content/presentation/content_pack_controller.dart';
import 'package:exam_night/features/content/presentation/content_status_card.dart';
import 'package:exam_night/features/goal/domain/daily_goal.dart';
import 'package:exam_night/features/goal/presentation/daily_goal_controller.dart';
import 'package:exam_night/features/home/presentation/home_screen.dart';
import 'package:exam_night/features/presence/domain/presence_repository.dart';
import 'package:exam_night/features/presence/domain/presence_snapshot.dart';
import 'package:exam_night/features/plan/presentation/study_plan_screen.dart';
import 'package:exam_night/features/report/presentation/report_screen.dart';
import 'package:exam_night/features/settings/presentation/about_screen.dart';
import 'package:exam_night/features/settings/presentation/reconnect_screen.dart';
import 'package:exam_night/features/settings/presentation/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      grade: 4, balance: 480, updatedAt: DateTime.utc(2026, 12, 22));
}

class _ShotAuth implements AuthRepository {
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
  Future<StudentAccount> myAccount(String token) async => const StudentAccount(
        displayName: 'إيماد',
        grade: 4,
        loginNo: '42',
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

  static final StudentSession _session = StudentSession(
    token: 'shot-token',
    studentId: 'shot-student',
    displayName: 'إيماد',
    grade: 4,
    loginNo: '42',
    schoolType: 'government',
    signedInAt: DateTime.utc(2026, 12, 22),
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
      Stream<PresenceSnapshot>.value(PresenceSnapshot(
        online: const [
          OnlineStudent(studentId: 'shot-student', displayName: 'إيماد', grade: 4),
          OnlineStudent(studentId: 's2', displayName: 'يوسف', grade: 4),
          OnlineStudent(studentId: 's3', displayName: 'مريم', grade: 4),
        ],
        source: PresenceSource.heartbeat,
        updatedAt: DateTime(2026, 12, 22, 21, 24),
      ));

  @override
  Future<void> stop() async {}
}

class _FakeBoards implements LeaderboardRepository {
  @override
  Future<Leaderboard> fetch(String token) async {
    LeaderboardEntry row(String id, String name, int grade, int points, int rank) =>
        LeaderboardEntry(
          studentId: id,
          displayName: name,
          grade: grade,
          points: points,
          rank: rank,
        );
    final grade4 = [
      row('a', 'إيماد', 4, 480, 1),
      row('b', 'يوسف', 4, 420, 2),
      row('c', 'مريم', 4, 360, 3),
      row('d', 'خالد', 4, 300, 4),
    ];
    return Leaderboard(
      grades: [
        for (final grade in Leaderboard.allGrades)
          GradeBoard(
            grade: grade,
            entries: grade == 4
                ? grade4
                : [row('g$grade', 'طالب $grade', grade, 100, 1)],
          ),
      ],
      overall: [
        row('a', 'إيماد', 4, 480, 1),
        row('b', 'يوسف', 4, 420, 2),
        row('x', 'سلمى', 6, 400, 3),
      ],
      asOf: DateTime(2026, 12, 22, 21, 30),
    );
  }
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

  /// بنك حقيقي كامل (٨٨٧٤ سؤال) للقطة «بعد التحميل الكامل». بيتقرأ من
  /// PACK_FIXTURE لو موجود، عشان الصورة تقول الرقم الحقيقي مش رقم البداية.
  ContentPack? fullPack;

  setUpAll(() async {
    pack = ContentPack.fromJson(
      jsonDecode(File('assets/content/content_pack.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    final fixture = Platform.environment['PACK_FIXTURE'];
    if (fixture != null && File(fixture).existsSync()) {
      final live = ContentPack.fromJson(
          jsonDecode(File(fixture).readAsStringSync()) as Map<String, dynamic>);
      fullPack = ContentPack(
        version: live.version,
        label: live.label,
        schemaVersion: live.schemaVersion,
        publishedAt: live.publishedAt,
        subjects: live.subjects,
        questions: live.questions,
        characters: pack.characters,
        grade: live.grade,
        downloaded: true,
      );
    }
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

  Future<void> pump(
    WidgetTester tester,
    ThemeData theme,
    Widget home, {
    List<Override> extra = const [],
    String out = '',
    bool settle = true,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        fileStoreProvider.overrideWithValue(
            FileStore(directory: Directory.systemTemp.createTempSync('cs'))),
        authRepositoryProvider.overrideWithValue(_ShotAuth()),
        balanceRepositoryProvider.overrideWithValue(_FakeBalance()),
        presenceRepositoryProvider.overrideWithValue(_FakePresence()),
        contentPackProvider.overrideWith((ref) async => pack),
        charactersProvider.overrideWith((ref) async => pack.characters),
        dailyGoalProvider.overrideWith((ref) async => DailyGoal.fromJson(const {
              'day': '2026-12-22',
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

    // صور الشخصيات لازم تكون محمّلة قبل الصورة.
    final context = tester.element(find.byType(Scaffold).first);
    await tester.runAsync(() async {
      for (final c in pack.characters) {
        await precacheImage(AssetImage(c.avatarPath), context);
        await precacheImage(
          AssetImage(c.artFor(CharacterMood.idle)),
          context,
        );
      }
    });
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(milliseconds: 250));
    }
    if (out.isNotEmpty) await _shoot(tester, out);
  }

  for (final entry in {
    'light': AppTheme.light(),
    'dark': AppTheme.dark(),
  }.entries) {
    final mode = entry.key;
    final theme = entry.value;

    testWidgets('home $mode', (tester) async {
      await pump(tester, theme, const HomeScreen(),
          out: '/downloads/changes_home_$mode.png');
    });

    testWidgets('me tab $mode', (tester) async {
      await pump(tester, theme, const HomeScreen());
      await tester.tap(find.text(Strings.tabMe).last);
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/changes_me_$mode.png');
    });

    testWidgets('settings $mode', (tester) async {
      await pump(tester, theme, const SettingsScreen());
      await tester.scrollUntilVisible(
        find.text(Strings.settingsAbout),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/changes_settings_$mode.png');
    });

    testWidgets('about $mode', (tester) async {
      await pump(tester, theme, const AboutScreen(),
          out: '/downloads/changes_about_$mode.png');
    });

    testWidgets('reconnect $mode', (tester) async {
      await pump(tester, theme, const ReconnectScreen(),
          out: '/downloads/changes_reconnect_$mode.png');
    });

    testWidgets('purse $mode', (tester) async {
      await pump(
        tester,
        theme,
        Scaffold(
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const PurseIcon(size: 160),
                    const SizedBox(width: 24),
                    Image.asset('assets/icon/safe.png', width: 160),
                  ],
                ),
                const SizedBox(height: 24),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    PurseIcon(size: 22),
                    SizedBox(width: 12),
                    PurseIcon(size: 48),
                    SizedBox(width: 12),
                    PurseIcon(size: 64),
                  ],
                ),
              ],
            ),
          ),
        ),
        out: '/downloads/changes_purse_$mode.png',
      );
    });

    testWidgets('study plan card $mode', (tester) async {
      await pump(
        tester,
        theme,
        const HomeScreen(),
      );
      await tester.scrollUntilVisible(
        find.text(Strings.studyPlanHint),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/changes_plan_$mode.png');
    });

    testWidgets('badges $mode', (tester) async {
      await pump(
        tester,
        theme,
        Scaffold(
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final glyph in BadgeGlyph.values)
                      BadgeIcon(glyph: glyph, size: 68),
                  ],
                ),
                const SizedBox(height: 28),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final size in [26.0, 30.0, 34.0])
                      for (final glyph in BadgeGlyph.values)
                        BadgeIcon(glyph: glyph, size: size),
                  ],
                ),
              ],
            ),
          ),
        ),
        out: '/downloads/changes_badges_$mode.png',
      );
    });

    testWidgets('strip $mode', (tester) async {
      await pump(tester, theme, const HomeScreen());
      // ننزل لكارت الشخصيات في الرئيسية.
      await tester.scrollUntilVisible(
        find.byType(CharactersStripCard),
        260,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      // صور الشخصيات بتتحمّل من الـbundle بشكل غير متزامن حقيقي، ولازم
      // runAsync عشان تخلص قبل التصوير.
      await tester.runAsync(
        () async => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/changes_strip_$mode.png');

      // بعد ضغطة السهم الشمال: سليم بلبس الأزهر، واقف بالطول.
      await tester.tap(find.byIcon(Icons.chevron_left_rounded).first);
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/changes_strip_azhar_$mode.png');
    });

    testWidgets('strip five $mode', (tester) async {
      // اختيار «خمس خانات في صف واحد» (٥٦ بكسل) للمقارنة.
      await pump(
        tester,
        theme,
        Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: const CharactersStripCard(maxSlots: 5),
          ),
        ),
      );
      await tester.runAsync(
        () async => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/changes_strip_five_$mode.png');
    });

    testWidgets('content prompt $mode', (tester) async {
      // كارت المحتوى زي ما الطالب شايفه: الشريط الأحمر + زرار التنزيل + سبب
      // الفشل. الباكدج هنا هو «محتوى البداية» (169 سؤال، مش منزّل).
      await pump(
        tester,
        theme,
        const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: ContentStatusCard(),
          ),
        ),
        extra: [
          contentPackProvider.overrideWith((ref) async => pack),
          schoolPackProvider.overrideWith((ref) async => pack),
          contentRefreshProvider.overrideWith(
            (ref) async => throw const AppFailure(FailureCode.network),
          ),
        ],
      );
      await _shoot(tester, '/downloads/changes_content_prompt_$mode.png');
    });

    testWidgets('content downloading $mode', (tester) async {
      // التحميل المجزّأ شغّال: تقدّم حقيقي «نزّل ٣٠٠٠ من ٨٨٧٤» بدل سبينر
      // ما بيقولش حاجة، والشريط الأحمر لسه موجود لحد ما الدفعات تخلص.
      await pump(
        tester,
        theme,
        const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: ContentStatusCard(),
          ),
        ),
        extra: [
          contentPackProvider.overrideWith((ref) async => pack),
          schoolPackProvider.overrideWith((ref) async => pack),
          contentRefreshProvider
              .overrideWith((ref) => Completer<bool>().future),
          contentDownloadProgressProvider
              .overrideWith((ref) => (done: 3000, total: 8874)),
        ],
        settle: false,
      );
      await _shoot(tester, '/downloads/changes_content_downloading_$mode.png');
    });

    testWidgets('content done $mode', (tester) async {
      // بعد ما كل الدفعات خلصت: مفيش شريط أحمر، والزرار رجع طبيعي.
      final done = fullPack ??
          ContentPack(
            version: pack.version,
            label: pack.label,
            schemaVersion: pack.schemaVersion,
            publishedAt: pack.publishedAt,
            subjects: pack.subjects,
            questions: pack.questions,
            characters: pack.characters,
            grade: pack.grade,
            downloaded: true,
          );
      await pump(
        tester,
        theme,
        const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: ContentStatusCard(),
          ),
        ),
        extra: [
          contentPackProvider.overrideWith((ref) async => done),
          schoolPackProvider.overrideWith((ref) async => done),
          contentRefreshProvider.overrideWith((ref) async => false),
        ],
      );
      await _shoot(tester, '/downloads/changes_content_done_$mode.png');
    });

    testWidgets('board $mode', (tester) async {
      // شاشة الترتيب بالبيانات اللي هترجع من الدالة على السيرفر.
      await pump(
        tester,
        theme,
        const LeaderboardScreen(),
        extra: [
          leaderboardRepositoryProvider.overrideWithValue(_FakeBoards()),
        ],
      );
      await _shoot(tester, '/downloads/changes_board_$mode.png');
    });

    testWidgets('grade $mode', (tester) async {
      // شاشة الصفوف: عدد أسئلة كل صف من السيرفر جنب اسمه.
      await pump(
        tester,
        theme,
        const GradeScreen(),
        extra: [
          contentPackProvider.overrideWith((ref) async => pack),
          schoolPackProvider.overrideWith((ref) async => pack),
          gradeCountsProvider.overrideWith((ref) async => const {
                1: 5076,
                2: 4980,
                3: 6000,
                4: 8940,
                5: 8874,
                6: 7298,
              }),
        ],
      );
      await _shoot(tester, '/downloads/changes_grade_$mode.png');
    });

    testWidgets('characters $mode', (tester) async {
      await pump(tester, theme, const HomeScreen());
      // تاب «مدرسين اللعبة» اتشال من الشريط (بقى «سيشن»)، والشاشة بتتفتح من
      // كارت الرئيسية — فبنفتحها هنا من الكارت مش من تاب.
      await tester.tap(find.text(Strings.charactersTitle).first);
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/changes_characters_$mode.png');
    });
  }

  testWidgets('name change dialog', (tester) async {
    await pump(tester, AppTheme.light(), const HomeScreen());
    await tester.tap(find.text(Strings.tabMe).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.accountName).first);
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/changes_name_dialog.png');
  });

  // نفس الحوارين في الوضع الغامق — السطح والكتابة من الثيم.
  testWidgets('name change dialog dark', (tester) async {
    await pump(tester, AppTheme.dark(), const HomeScreen());
    await tester.tap(find.text(Strings.tabMe).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.accountName).first);
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/dialog_name_dark.png');
  });

  testWidgets('password dialog dark', (tester) async {
    await pump(tester, AppTheme.dark(), const HomeScreen());
    await tester.tap(find.text(Strings.tabMe).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.accountPassword).first);
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/dialog_password_dark.png');
  });
  // شاشات مفتوحة كـroute (مش كـhome) عشان سهم الرجوع يبان في الصورة.
  for (final entry in {
    'settings': () => const SettingsScreen(),
    'about': () => const AboutScreen(),
    'reconnect': () => const ReconnectScreen(),
    'plan': () => const StudyPlanScreen(),
    'leaderboard': () => const LeaderboardScreen(),
    'report': () => const ReportScreen(),
    'grade': () => const GradeScreen(),
  }.entries) {
    testWidgets('pushed ${entry.key} dark', (tester) async {
      await pump(tester, AppTheme.dark(), _Pushed(entry.value()));
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/pushed_${entry.key}_dark.png');
    });
  }

}


/// بيفتح [child] كـroute فوق شاشة جذر — عشان سهم الرجوع يظهر زي التطبيق.
class _Pushed extends StatefulWidget {
  const _Pushed(this.child);
  final Widget child;
  @override
  State<_Pushed> createState() => _PushedState();
}

class _PushedState extends State<_Pushed> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => widget.child),
      );
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: SizedBox.shrink());
}
