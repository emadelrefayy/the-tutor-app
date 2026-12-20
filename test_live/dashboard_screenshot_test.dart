// Renders the teacher screens to PNG files so they can be looked at, at phone
// size, with a real Arabic font. Not part of the default suite:
//
//   flutter test test_live/dashboard_screenshot_test.dart
//
// It writes to /downloads/. Nothing here talks to a server.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/features/dashboard/domain/honour_entry_row.dart';
import 'package:exam_night/features/dashboard/domain/roster_student.dart';
import 'package:exam_night/features/dashboard/domain/teacher_repository.dart';
import 'package:exam_night/features/dashboard/domain/week_board_row.dart';
import 'package:exam_night/features/dashboard/presentation/dashboard_controller.dart';
import 'package:exam_night/features/dashboard/presentation/honour_tab.dart';
import 'package:exam_night/features/dashboard/presentation/week_board_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const String fontPath =
    '/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf';

class _FakeTeacher implements TeacherRepository {
  @override
  Future<TeacherRoster> roster(String teacherKey) async =>
      const TeacherRoster(students: [], onlineCount: 0);
  @override
  Future<RosterStudent> addStudent({
    required String teacherKey,
    required String name,
    required int grade,
  }) async =>
      throw UnimplementedError();
  @override
  Future<void> resetPin({
    required String teacherKey,
    required String studentId,
  }) async {}
  @override
  Future<List<WeekBoardRow>> weekBoard(String teacherKey) async => const [];
  @override
  Future<List<HonourEntryRow>> honourEntries(String teacherKey) async =>
      const [];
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

const _rows = [
  WeekBoardRow(
    place: 1,
    studentId: 's1',
    displayName: 'نور عبد الرحمن',
    grade: 1,
    weekPoints: 145,
    daysPlayed: 4,
    correct: 12,
    answered: 15,
  ),
  WeekBoardRow(
    place: 2,
    studentId: 's2',
    displayName: 'سيف الدين',
    grade: 1,
    weekPoints: 120,
    daysPlayed: 3,
    correct: 9,
    answered: 12,
  ),
  WeekBoardRow(
    place: 2,
    studentId: 's3',
    displayName: 'مريم',
    grade: 1,
    weekPoints: 120,
    daysPlayed: 2,
    correct: 8,
    answered: 11,
  ),
  WeekBoardRow(
    place: 4,
    studentId: 's4',
    displayName: 'يحيى',
    grade: 1,
    weekPoints: 40,
    daysPlayed: 1,
    correct: 4,
    answered: 6,
  ),
];

const _entries = [
  HonourEntryRow(
    entryId: 'e1',
    studentId: 's1',
    displayName: 'نور عبد الرحمن',
    grade: 1,
    achievement: 'أتقن الحروف المتصلة في تحدي الأسبوع',
    photoStatus: 'pending',
    hasConsent: true,
  ),
  HonourEntryRow(
    entryId: 'e2',
    studentId: 's2',
    displayName: 'سيف الدين',
    grade: 1,
    achievement: 'ساعد زميله في الواجب',
    photoStatus: 'none',
    hasConsent: false,
  ),
  HonourEntryRow(
    entryId: 'e3',
    studentId: 's3',
    displayName: 'مريم',
    grade: 1,
    achievement: 'ما غابش ولا يوم',
    photoStatus: 'approved',
    hasConsent: true,
  ),
];

Widget _wrap(Widget child, List<Override> overrides) {
  // The app's own theme, with the Arabic font applied on top. A bare ThemeData
  // here would paint a different app than the one that ships.
  // Two styles in the app's theme are written out in full, so they do not
  // inherit a family; in a test that means boxes. They get the Arabic face here
  // and nowhere else, which keeps the app itself free of a hard-coded font.
  final base = AppTheme.light();
  final theme = base.copyWith(
    appBarTheme: base.appBarTheme.copyWith(
      titleTextStyle:
          base.appBarTheme.titleTextStyle?.copyWith(fontFamily: 'NotoKufi'),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: base.filledButtonTheme.style?.copyWith(
        textStyle: const WidgetStatePropertyAll(
          TextStyle(
            fontFamily: 'NotoKufi',
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ),
  );
  return ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: theme,
        locale: const Locale('ar'),
        builder: (context, inner) =>
            Directionality(textDirection: TextDirection.rtl, child: inner!),
        home: Scaffold(
          appBar: AppBar(title: const Text('لوحة المدرّس')),
          body: child,
        ),
      ),
    );
}

Future<void> _shoot(WidgetTester tester, String path) async {
  final boundary = tester.firstRenderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    // The theme asks for the default family, which in a test has no glyphs.
    // Loading the Arabic face under that name, and the icon font, is what makes
    // the picture show the app rather than boxes.
    for (final entry in {
      'NotoKufi': fontPath,
      'Roboto': fontPath,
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

  testWidgets('week board at phone size', (tester) async {
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(
      RepaintBoundary(
        child: const WeekBoardTab(),
      ),
      [teacherWeekBoardProvider.overrideWith((ref) async => _rows)],
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _shoot(tester, '/downloads/dashboard_week.png');
  });

  testWidgets('honour board at phone size', (tester) async {
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(
      RepaintBoundary(
        child: const HonourTab(),
      ),
      [
        teacherKeyProvider.overrideWith((ref) => 'key'),
        teacherRepositoryProvider.overrideWithValue(_FakeTeacher()),
        teacherHonourEntriesProvider.overrideWith((ref) async => _entries),
        teacherWeekBoardProvider.overrideWith((ref) async => _rows),
      ],
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _shoot(tester, '/downloads/dashboard_honour.png');
  });
}
