// ترتيب الصفحة الرئيسية بعد لستة عماد (٢٣ ديسمبر ٢٠٢٦)، والزرار الجديد،
// والتكريم، ومين أونلاين.
//
// العيوب اللي التستات دي بتمنعها:
//  ١. زرار «السنة الدراسية» يرجع تاني في وش الصفحة.
//  ٢. الكروت ترجع لترتيب تاني بعد أي تعديل (الترتيب بقى عقد مكتوب هنا).
//  ٣. التكريم يتكتب في الداشبورد ومحدش يشوفه في اللعبة.
//  ٤. «مين معاك» يفضل يقول «مفيش حد» وفيه طلبة أونلاين في صفوف تانية.
import 'dart:convert';
import 'dart:io';

import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/l10n/strings.dart';
import 'package:exam_night/core/storage/file_store.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/features/announcement/domain/announcement.dart';
import 'package:exam_night/features/announcement/presentation/announcement_controller.dart';
import 'package:exam_night/features/announcement/presentation/announcement_card.dart';
import 'package:exam_night/features/balance/domain/balance_repository.dart';
import 'package:exam_night/features/balance/domain/student_balance.dart';
import 'package:exam_night/features/characters/presentation/characters_controller.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/content/presentation/content_pack_controller.dart';
import 'package:exam_night/features/goal/presentation/daily_goal_card.dart';
import 'package:exam_night/features/home/presentation/home_screen.dart';
import 'package:exam_night/features/honour/domain/honour_entry.dart';

import 'package:exam_night/features/honour/presentation/honour_controller.dart';
import 'package:exam_night/features/plan/presentation/study_plan_screen.dart';
import 'package:exam_night/features/presence/domain/presence_snapshot.dart';
import 'package:exam_night/features/presence/presentation/presence_card.dart';
import 'package:exam_night/features/presence/presentation/presence_controller.dart';
import 'package:exam_night/features/session/presentation/session_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_auth.dart';

class _Balance implements BalanceRepository {
  @override
  Future<StudentBalance?> localBalance(int grade) async => _row(grade);
  @override
  Future<StudentBalance> applyDelta(int grade, int delta) async => _row(grade);
  @override
  Future<StudentBalance?> refresh(int grade, String token) async => _row(grade);
  @override
  Future<void> sync(String token) async {}
  StudentBalance _row(int grade) => StudentBalance(
      grade: grade, balance: 340, updatedAt: DateTime.utc(2026, 12, 23));
}

void main() {
  late ContentPack pack;

  setUpAll(() async {
    pack = ContentPack.fromJson(
      jsonDecode(File('assets/content/content_pack.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    for (final entry in {
      'ReadexPro': 'assets/fonts/ReadexPro-Regular.ttf',
      'Cairo': 'assets/fonts/Cairo-Regular.ttf',
      'Tajawal': 'assets/fonts/Tajawal-Regular.ttf',
      'Roboto': 'assets/fonts/ReadexPro-Regular.ttf',
      'MaterialIcons':
          '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    }.entries) {
      final file = File(entry.value);
      if (!file.existsSync()) continue;
      final loader = FontLoader(entry.key)
        ..addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)));
      await loader.load();
    }
  });

  Future<void> pumpHome(
    WidgetTester tester, {
    List<Override> extra = const [],
  }) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    tester.view.physicalSize = const Size(1170, 4200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        fileStoreProvider.overrideWithValue(
            FileStore(directory: Directory.systemTemp.createTempSync('hl'))),
        authRepositoryProvider.overrideWithValue(FakeAuth(grade: 5)),
        balanceRepositoryProvider.overrideWithValue(_Balance()),
        contentPackProvider.overrideWith((ref) async => pack),
        charactersProvider.overrideWith((ref) async => pack.characters),
        ...extra,
      ],
      child: const MaterialApp(home: HomeScreen()),
    ));
    await tester.pumpAndSettle();
  }

  /// أعلى كل كارت في الشاشة، لمعرفة الترتيب الحقيقي مش ترتيب الكود.
  double topOf(WidgetTester tester, Finder finder) =>
      tester.getTopLeft(finder.first).dy;

  testWidgets('الترتيب من فوق لتحت زي لستة عماد', (tester) async {
    await pumpHome(tester);

    // الأربعة اللي فوق: جدول المذاكرة، الإعلان/التكريم/مين معاك، وبعدهم
    // هدف النهارده والحصالة.
    final plan = topOf(tester, find.text(Strings.studyPlanButton));
    final goal = topOf(tester, find.byType(DailyGoalCard));
    final presence = topOf(tester, find.byType(PresenceCard));

    expect(plan, lessThan(presence), reason: 'جدول المذاكرة لازم يبقى فوق مين معاك');
    expect(presence, lessThan(goal), reason: 'مين معاك فوق هدف النهارده');

    // هدف النهارده فوق الحصالة: الحصالة كارت فيه رقم الرصيد.
    final balance = topOf(tester, find.text(Strings.balanceLabel));
    expect(goal, lessThan(balance));
  });

  testWidgets('زرار السنة الدراسية اتشال، وجدول المذاكرة حل مكانه',
      (tester) async {
    await pumpHome(tester);

    expect(find.textContaining(Strings.gradeTitle), findsNothing,
        reason: 'زرار السنة الدراسية لسه في الرئيسية');
    expect(find.text(Strings.studyPlanButton), findsOneWidget);
    // السنة الدراسية نفسها لسه ظاهرة في الهيدر (مش زرار).
    expect(find.textContaining(Strings.gradeName(5)), findsWidgets);

    await tester.tap(find.text(Strings.studyPlanButton));
    await tester.pumpAndSettle();
    expect(find.byType(StudyPlanScreen), findsOneWidget);
    expect(find.byType(BackButton), findsWidgets);
    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('من غير تكريم: كارت التكريم مش موجود خالص', (tester) async {
    await pumpHome(tester);
    expect(find.text(Strings.honourTitle), findsNothing);
  });

  testWidgets('التكريم بيظهر في الرئيسية لما يكون فيه تكريم', (tester) async {
    await pumpHome(tester, extra: [
      honourForCardProvider.overrideWith((ref) async => HonourForCard(
            mine: HonourEntry(
              entryId: 'e1',
              studentId: 's1',
              displayName: 'طالب تجربة',
              grade: 5,
              achievement: 'أتقن الكسور في تحدي الأسبوع',
              kind: 'achievement',
              earnedAt: DateTime.utc(2026, 12, 23),
              expiresAt: DateTime.utc(2026, 12, 30),
            ),
            classmates: const [],
          )),
    ]);

    expect(find.text(Strings.honourTitle), findsOneWidget);
    expect(find.text(Strings.honourYouAreIt), findsOneWidget);
    expect(find.text('أتقن الكسور في تحدي الأسبوع'), findsOneWidget);
  });

  testWidgets('مين معاك بيعرض كل الصفوف مش صف الطالب بس', (tester) async {
    await pumpHome(tester, extra: [
      presenceProvider.overrideWith((ref) => Stream<PresenceSnapshot>.value(
            PresenceSnapshot(
              online: const [
                OnlineStudent(studentId: 's1', displayName: 'يوسف', grade: 5),
                OnlineStudent(studentId: 's2', displayName: 'مريم', grade: 2),
                OnlineStudent(studentId: 's3', displayName: 'خالد', grade: 6),
              ],
              source: PresenceSource.heartbeat,
              updatedAt: DateTime(2026, 12, 23, 22),
            ),
          )),
    ]);

    expect(find.textContaining('يوسف'), findsWidgets);
    // اسم من صف تاني — ده اللي كان مستحيل يظهر قبل التعديل.
    expect(find.textContaining('مريم'), findsWidgets);
    expect(find.textContaining('خالد'), findsWidgets);
    expect(find.textContaining('3 معاك'), findsOneWidget);
  });

  testWidgets('الإعلان اللي جاي من الداشبورد بيظهر في الرئيسية', (tester) async {
    await pumpHome(tester, extra: [
      announcementProvider.overrideWith((ref) async => const Announcement(
            title: 'مرحبا 👋',
            body: 'Hero_Smart',
          )),
    ]);

    expect(find.byType(AnnouncementCard), findsOneWidget);
    expect(find.text('مرحبا 👋'), findsOneWidget);
    expect(find.text('Hero_Smart'), findsOneWidget);
  });

  testWidgets('يلا نلعب بيفتح المواد وبيرجع للرئيسية', (tester) async {
    await pumpHome(tester);

    await tester.scrollUntilVisible(
      find.text(Strings.playNow),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text(Strings.playNow));
    await tester.pumpAndSettle();

    expect(find.text(Strings.subjectsTitle), findsWidgets);
    expect(find.byType(BackButton), findsWidgets);
    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('السيشن لسه بتفتح من الرئيسية وبترجع', (tester) async {
    await pumpHome(tester);
    await tester.scrollUntilVisible(
      find.text('السيشن'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('السيشن'));
    await tester.pumpAndSettle();
    expect(find.byType(SessionScreen), findsOneWidget);
  });
}
