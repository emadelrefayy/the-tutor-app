// صورة حقيقية لصفوف الطلبة في اللوحة بعد ما ظهر رقم الدخول.
//
//   flutter test tool/roster_shot.dart
//
// الصورة بتتحفظ في /downloads/teacher_roster_login.png

import 'dart:io';
import 'dart:ui' as ui;

import 'package:exam_night/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teacher_app/features/dashboard/domain/roster_student.dart';
import 'package:teacher_app/features/dashboard/presentation/dashboard_screen.dart';

const _students = [
  RosterStudent(
    studentId: 's1',
    displayName: 'نور محمد',
    grade: 4,
    studentNumber: 7,
    balance: 450,
    pinSet: true,
    loginNo: '418072',
    schoolType: 'government',
  ),
  RosterStudent(
    studentId: 's2',
    displayName: 'سيف أحمد',
    grade: 4,
    studentNumber: 8,
    balance: 1335,
    pinSet: true,
    loginNo: '730154',
    schoolType: 'languages',
  ),
  RosterStudent(
    studentId: 's3',
    displayName: 'ملك حسن',
    grade: 3,
    studentNumber: 9,
    balance: 120,
    pinSet: false,
    loginNo: '205937',
    schoolType: 'government',
  ),
];

void main() {
  setUpAll(() async {
    // الخطوط لازم تتحمّل في الاختبار، وإلا العربي والأيقونات بيطلعوا مربعات.
    Future<void> load(String family, String path) async {
      final bytes = File(path).readAsBytesSync();
      final loader = FontLoader(family)
        ..addFont(Future.value(bytes.buffer.asByteData()));
      await loader.load();
    }

    await load('Tajawal', 'assets/fonts/Tajawal-Regular.ttf');
    await load('ReadexPro', '../assets/fonts/ReadexPro-Regular.ttf');
    await load('Cairo', '../assets/fonts/Cairo-Regular.ttf');
    await load(
      'MaterialIcons',
      '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
  });

  testWidgets('صورة صفوف اللوحة', (tester) async {
    final base = AppTheme.light();
    await tester.binding.setSurfaceSize(const Size(420, 560));
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: base.copyWith(
          textTheme: base.textTheme.apply(fontFamily: 'Tajawal'),
          primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'Tajawal'),
        ),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: RepaintBoundary(
          key: const ValueKey('shot-root'),
          child: Scaffold(
            appBar: AppBar(title: const Text('لوحة المدرّس')),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final student in _students)
                  RosterRow(student: student, onResetPin: () {}),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final boundary = tester.firstRenderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('shot-root')),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/teacher_roster_login.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
    });
  });
}
