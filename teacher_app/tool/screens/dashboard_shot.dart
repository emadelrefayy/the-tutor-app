// Walks the teacher app and writes a PNG for each screen, at phone size, with
// the app's own theme and font.
//
//   flutter test tool/screens/dashboard_shot.dart
//
// The network is stood in for: the roster, the week board and the honour board
// are the only things faked. Everything else is the real widget tree.
// Writes to /downloads/.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/core/theme/app_theme.dart';
import 'package:teacher_app/features/dashboard/domain/honour_entry_row.dart';
import 'package:teacher_app/features/dashboard/domain/roster_student.dart';
import 'package:teacher_app/features/dashboard/domain/teacher_repository.dart';
import 'package:teacher_app/features/dashboard/domain/week_board_row.dart';
import 'package:teacher_app/features/dashboard/presentation/dashboard_screen.dart';
import 'package:teacher_app/teacher_providers.dart';

class _FakeTeacher implements TeacherRepository {
  @override
  Future<TeacherRoster> roster(String teacherKey) async => TeacherRoster(
        onlineCount: 2,
        students: const [
          RosterStudent(
              studentId: 's1',
              displayName: 'ياسين هاني',
              grade: 4,
              studentNumber: 1,
              balance: 13335,
              pinSet: true),
          RosterStudent(
              studentId: 's2',
              displayName: 'سلمى محمود',
              grade: 4,
              studentNumber: 2,
              balance: 500,
              pinSet: true),
          RosterStudent(
              studentId: 's3',
              displayName: 'مالك إبراهيم',
              grade: 4,
              studentNumber: 3,
              balance: 540,
              pinSet: false),
        ],
      );

  @override
  Future<RosterStudent> addStudent({
    required String teacherKey,
    required String name,
    required int grade,
  }) async =>
      throw UnimplementedError();

  @override
  Future<void> resetPin(
      {required String teacherKey, required String studentId}) async {}

  @override
  Future<List<WeekBoardRow>> weekBoard(String teacherKey) async => const [
        WeekBoardRow(
            place: 1,
            studentId: 's1',
            displayName: 'ياسين هاني',
            grade: 4,
            weekPoints: 480,
            daysPlayed: 4,
            correct: 41,
            answered: 48),
        WeekBoardRow(
            place: 2,
            studentId: 's2',
            displayName: 'سلمى محمود',
            grade: 4,
            weekPoints: 320,
            daysPlayed: 3,
            correct: 30,
            answered: 40),
      ];

  @override
  Future<List<HonourEntryRow>> honourEntries(String teacherKey) async => const [
        HonourEntryRow(
            entryId: 'e1',
            studentId: 's1',
            displayName: 'ياسين هاني',
            grade: 4,
            achievement: 'أتقن الكسور في تحدي الأسبوع',
            photoStatus: 'approved',
            hasConsent: true),
      ];

  @override
  Future<void> recordConsent({
    required String teacherKey,
    required String entryId,
    required String reference,
  }) async {}

  @override
  Future<void> reviewHonourPhoto({
    required String teacherKey,
    required String entryId,
    required bool approve,
    String? reason,
  }) async {}

  @override
  Future<void> grantHonour({
    required String teacherKey,
    required String studentId,
    required String achievement,
  }) async {}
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
  setUpAll(() async {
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

  testWidgets('the teacher dashboard: the key, the roster, the boards',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await KeyValueStore.open();
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          teacherStoreProvider.overrideWithValue(store),
          teacherRepositoryProvider.overrideWithValue(_FakeTeacher()),
        ],
        child: RepaintBoundary(
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, inner) =>
                Directionality(textDirection: TextDirection.rtl, child: inner!),
            home: const DashboardScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/teacher_01_key.png');

    await tester.enterText(find.byType(TextField).first, 'teacher-key-123');
    await tester.tap(find.text('افتح اللوحة'));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/teacher_02_roster.png');

    await tester.tap(find.text('نقاط الأسبوع'));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/teacher_03_week.png');

    await tester.tap(find.text('لوحة الشرف'));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/teacher_04_honour.png');

    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
