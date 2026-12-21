import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/storage/file_store.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/features/auth/domain/auth_repository.dart';
import 'package:exam_night/features/auth/domain/student_session.dart';
import 'package:exam_night/features/balance/domain/balance_repository.dart';
import 'package:exam_night/features/balance/domain/student_balance.dart';
import 'package:exam_night/features/characters/presentation/characters_controller.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/content/presentation/content_pack_controller.dart';
import 'package:exam_night/features/play/domain/attempt_outcome.dart';
import 'package:exam_night/features/play/domain/play_request.dart';
import 'package:exam_night/features/play/presentation/play_controller.dart';
import 'package:exam_night/features/play/presentation/round_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// صور بنك تكنولوجيا المعلومات للصف الخامس ترم ٢ (الجديد).
///
/// السؤالان هنا منقولان حرفيًا من البنك الحي: `G5T2-ICT-001` (صح/خطأ) و
/// `G5T2-ICT-005` (اختيار) — عشان الصورة تبيّن البنك نفسه مش نموذجًا مشابهًا.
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
      grade: 5, balance: 500, updatedAt: DateTime.utc(2026, 12, 21));
}

class _FakeAuth implements AuthRepository {
  @override
  Future<StudentSession?> restoreSession() async => StudentSession(
        token: 'shot-token',
        studentId: 'shot-student-5',
        displayName: 'طالب تجربة',
        grade: 5,
        signedInAt: DateTime.utc(2026, 12, 21),
      );
  @override
  Future<StudentSession> login({
    required String name,
    required String number,
    required String pin,
  }) async =>
      StudentSession(
        token: 'shot-token',
        studentId: 'shot-student-5',
        displayName: name,
        grade: 5,
        signedInAt: DateTime.utc(2026, 12, 21),
      );
  @override
  Future<void> signOut() async {}
}

class _FakeSubmitter implements AttemptSubmitter {
  @override
  Future<AttemptOutcome> submit({
    required String token,
    required String questionId,
    required int hintsUsed,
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

void main() {
  late ContentPack tfPack;
  late ContentPack choicePack;

  setUpAll(() async {
    final bundled = ContentPack.fromJson(
      jsonDecode(File('assets/content/content_pack.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    tfPack = ContentPack(
      version: bundled.version,
      label: bundled.label,
      schemaVersion: bundled.schemaVersion,
      publishedAt: bundled.publishedAt,
      subjects: bundled.subjects,
      characters: bundled.characters,
      questions: [
        const Question(
          id: 'G5T2-ICT-001',
          subjectId: 'ict',
          grade: 5,
          term: 2,
          unit: 'الوحدة الثالثة: المواطن الرقمي في عالم الإنترنت',
          lesson: 'مسئوليتي الرقمية تجاه الآخرين',
          difficulty: 1,
          prompt:
              'من المسؤولية الرقمية أن أفكر قبل أن أنشر صورة أو معلومة عن غيري.',
          options: ['صح', 'خطأ'],
          correctIndex: 0,
          explanation:
              'المسؤولية الرقمية تعني التفكير في أثر ما أنشره على الآخرين قبل النشر.',
          kind: QuestionKind.trueFalse,
        ),
      ],
    );
    choicePack = ContentPack(
      version: bundled.version,
      label: bundled.label,
      schemaVersion: bundled.schemaVersion,
      publishedAt: bundled.publishedAt,
      subjects: bundled.subjects,
      characters: bundled.characters,
      questions: [
        const Question(
          id: 'G5T2-ICT-005',
          subjectId: 'ict',
          grade: 5,
          term: 2,
          unit: 'الوحدة الثالثة: المواطن الرقمي في عالم الإنترنت',
          lesson: 'مسئوليتي الرقمية تجاه الآخرين',
          difficulty: 2,
          prompt: 'ما التصرف الصحيح إذا وصلتك رسالة تسخر من زميلك؟',
          options: [
            'أعيد إرسالها لأصدقائي',
            'أتركها دون أن أخبر أحدًا',
            'أرد عليها بسخرية مثله',
            'أحذفها وأخبر المعلم أو ولي الأمر',
          ],
          correctIndex: 3,
          explanation:
              'لا نشارك رسائل السخرية، والإبلاغ يحمي الزميل ويوقف السلوك.',
        ),
      ],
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

  Future<void> pumpRound(
      WidgetTester tester, ContentPack pack, String out, String subject) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        fileStoreProvider.overrideWithValue(
            FileStore(directory: Directory.systemTemp.createTempSync('ict'))),
        authRepositoryProvider.overrideWithValue(_FakeAuth()),
        balanceRepositoryProvider.overrideWithValue(_FakeBalance()),
        contentPackProvider.overrideWith((ref) async => pack),
        charactersProvider.overrideWith((ref) async => pack.characters),
        attemptSubmitterProvider.overrideWithValue(_FakeSubmitter()),
      ],
      child: RepaintBoundary(
        key: const ValueKey('shot-root'),
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: RoundScreen(subjectName: subject),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final container =
        ProviderScope.containerOf(tester.element(find.byType(RoundScreen)));
    container.read(playControllerProvider.notifier).start(
          const PlayRequest(grade: 5, subjectId: 'ict', term: 2),
        );
    await tester.pumpAndSettle();

    final intro = find.text('يلا نبدأ');
    if (intro.evaluate().isNotEmpty) {
      await tester.tap(intro.first);
      await tester.pumpAndSettle();
    }
    await tester.runAsync(() async {
      for (final c in pack.characters) {
        for (final mood in ['idle', 'happy', 'sad', 'thinking', 'celebrating']) {
          await precacheImage(
            AssetImage('assets/characters/${c.id}/$mood.png'),
            tester.element(find.byType(RoundScreen)),
          );
        }
      }
    });
    await tester.pumpAndSettle();
    await _shoot(tester, out);
  }

  testWidgets('ict g5 t2: true/false', (tester) async {
    await pumpRound(tester, tfPack, '/downloads/ict_tf.png', 'تكنولوجيا المعلومات');
    expect(find.text('صح'), findsWidgets);
    expect(find.text('خطأ'), findsWidgets);
  });

  testWidgets('ict g5 t2: choice', (tester) async {
    await pumpRound(tester, choicePack, '/downloads/ict_mc.png', 'تكنولوجيا المعلومات');
    expect(find.text('أحذفها وأخبر المعلم أو ولي الأمر'), findsOneWidget);
  });
}
