// صور شاشات جدول المذاكرة (فاتح وغامق) + شاشة الإضافة.
//
//   flutter test tool/screens/plan_shot.dart
//
// الصور بتتحفظ في /downloads/plan_*.png

import 'dart:io';
import 'dart:ui' as ui;

import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/features/plan/data/study_plan_store.dart';
import 'package:exam_night/features/plan/domain/study_plan.dart';
import 'package:exam_night/features/plan/presentation/study_plan_card.dart';
import 'package:exam_night/features/plan/presentation/study_plan_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  setUpAll(() async {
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

  Future<KeyValueStore> planStore() async {
    final today = studyDayIndex(DateTime.now());
    final tomorrow = (today + 1) % 7;
    final sessions = [
      StudySession(
        id: 'a',
        subject: StudySubject.math,
        day: today,
        startMinutes: 16 * 60,
        durationMinutes: 30,
      ),
      StudySession(
        id: 'b',
        subject: StudySubject.arabic,
        day: today,
        startMinutes: 17 * 60 + 30,
        durationMinutes: 30,
      ),
      StudySession(
        id: 'c',
        subject: StudySubject.science,
        day: tomorrow,
        startMinutes: 15 * 60,
        durationMinutes: 30,
      ),
      StudySession(
        id: 'd',
        subject: StudySubject.english,
        day: tomorrow,
        startMinutes: 18 * 60,
        durationMinutes: 30,
      ),
    ];
    final kv = KeyValueStore(await SharedPreferences.getInstance());
    await StudyPlanStore(kv).write(sessions);
    return kv;
  }

  Future<void> pump(
    WidgetTester tester,
    ThemeData theme,
    KeyValueStore kv,
    Widget home,
  ) async {
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [keyValueStoreProvider.overrideWithValue(kv)],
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
    await tester.pumpAndSettle();
  }

  testWidgets('جدولي فاتح', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pump(tester, AppTheme.light(), await planStore(),
        const StudyPlanScreen());
    await _shoot(tester, '/downloads/plan_light.png');
  });

  testWidgets('جدولي غامق', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pump(tester, AppTheme.dark(), await planStore(),
        const StudyPlanScreen());
    await _shoot(tester, '/downloads/plan_dark.png');
  });

  testWidgets('اختيار المادة', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pump(tester, AppTheme.light(), await planStore(),
        const AddStudySessionScreen());
    await _shoot(tester, '/downloads/plan_add_subject.png');
  });

  testWidgets('اختيار الوقت', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pump(tester, AppTheme.light(), await planStore(),
        const AddStudySessionScreen());
    // مادة → يوم → شاشة الوقت
    await tester.tap(find.text('رياضيات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('كل يوم'));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/plan_add_time.png');
  });

  testWidgets('كارت الرئيسية', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pump(
      tester,
      AppTheme.dark(),
      await planStore(),
      Scaffold(
        appBar: AppBar(title: const Text('الرئيسية')),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: Column(children: [StudyPlanCard()]),
        ),
      ),
    );
    await _shoot(tester, '/downloads/plan_home_card.png');
  });
}
