// Renders the practice round, including a written question, to PNG files so
// the screens can be looked at with a real Arabic font. Not part of the
// default suite:
//
//   flutter test test_live/play_screenshot_test.dart
//
// It writes to /downloads/. Nothing here talks to a server.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/l10n/strings.dart';
import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/features/auth/domain/student_session.dart';
import 'package:exam_night/features/auth/presentation/auth_controller.dart';
import 'package:exam_night/features/characters/presentation/characters_controller.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/content/presentation/content_pack_controller.dart';
import 'package:exam_night/features/play/domain/attempt_outcome.dart';
import 'package:exam_night/features/play/presentation/play_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const String fontPath =
    '/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf';

class _FakeSubmitter implements AttemptSubmitter {
  @override
  Future<AttemptOutcome> submit({
    required String token,
    required String questionId,
    required bool hintUsed,
    int? chosenIndex,
    String? writtenAnswer,
  }) async =>
      const AttemptOutcome(
        saved: true,
        correct: true,
        points: 15,
        duplicate: false,
        capped: false,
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

Widget _wrap(ContentPack pack, {int grade = 1}) {
  final base = AppTheme.light();
  final theme = base.copyWith(
    filledButtonTheme: FilledButtonThemeData(
      style: base.filledButtonTheme.style?.copyWith(
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontFamily: 'NotoKufi', fontSize: 17, fontWeight: FontWeight.w600),
        ),
      ),
    ),
  );
  return ProviderScope(
    overrides: [
      currentSessionProvider.overrideWithValue(
        StudentSession(
          token: 't',
          studentId: 's',
          displayName: 'روما',
          grade: grade,
          signedInAt: DateTime.utc(2026, 12, 19),
        ),
      ),
      contentPackProvider.overrideWith((ref) async => pack),
      charactersProvider.overrideWith((ref) async => pack.characters),
      attemptSubmitterProvider.overrideWithValue(_FakeSubmitter()),
    ],
    child: MaterialApp(
      theme: theme,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, inner) =>
          Directionality(textDirection: TextDirection.rtl, child: inner!),
      home: const Scaffold(
        body: SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: PlayView(),
        ),
      ),
    ),
  );
}

void main() {
  late ContentPack pack;

  setUpAll(() async {
    // A real chain, not one font under every name: Noto Kufi has no
    // underscore, no "!" and no "✓", and a device fills those from another
    // font. DejaVu stands in for that other font here.
    for (final entry in {
      'NotoKufi': fontPath,
      'Noto Sans Arabic': fontPath,
      'Roboto': '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
      'DejaVu Sans': '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
      'MaterialIcons':
          '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    }.entries) {
      final file = File(entry.value);
      if (!file.existsSync()) continue;
      final loader = FontLoader(entry.key)
        ..addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)));
      await loader.load();
    }
    pack = ContentPack.fromJson(
      jsonDecode(File('assets/content/content_pack.json').readAsStringSync())
          as Map<String, dynamic>,
    );
  });

  testWidgets('a grade-one round with the term switch', (tester) async {
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(RepaintBoundary(child: _wrap(pack)));
    await tester.pumpAndSettle();
    expect(find.text(Strings.playTermOne), findsOneWidget);
    expect(find.text(Strings.playTermTwo), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _shoot(tester, '/downloads/play_term_switch.png');
  });

  testWidgets('a written question at phone size', (tester) async {
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // A written question a grade-four round would really serve: allowed from
    // grade two, and only when its answer cannot be marked wrong while right.
    final written = pack
        .playableFor(grade: 4, term: 1)
        .where((q) => q.kind == QuestionKind.written)
        .take(5)
        .toList();
    expect(written, isNotEmpty);
    final writtenPack = ContentPack(
      version: pack.version,
      label: pack.label,
      schemaVersion: pack.schemaVersion,
      publishedAt: pack.publishedAt,
      subjects: pack.subjects,
      questions: written,
      characters: pack.characters,
    );

    await tester.pumpWidget(
      RepaintBoundary(child: _wrap(writtenPack, grade: 4)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text(Strings.playCheck), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _shoot(tester, '/downloads/play_written.png');

    // And after answering, so the points line is in the picture too.
    await tester.enterText(find.byType(TextField), 'إجابة الطالب');
    await tester.tap(find.text(Strings.playCheck));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _shoot(tester, '/downloads/play_written_answered.png');
  });
}
