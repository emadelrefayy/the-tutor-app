import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/features/characters/presentation/characters_controller.dart';
import 'package:exam_night/core/storage/file_store.dart';
import 'package:exam_night/features/auth/domain/auth_repository.dart';
import 'package:exam_night/features/auth/domain/student_session.dart';
import 'package:exam_night/features/balance/domain/balance_repository.dart';
import 'package:exam_night/features/balance/domain/student_balance.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/content/presentation/content_pack_controller.dart';
import 'package:exam_night/features/play/domain/attempt_outcome.dart';
import 'package:exam_night/features/play/domain/play_request.dart';
import 'package:exam_night/features/play/domain/round_state.dart';
import 'package:exam_night/features/play/presentation/play_controller.dart';
import 'package:exam_night/features/play/presentation/round_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// صورة سؤال «صح/خطأ» على شاشة الجولة.
///
/// الباك هنا فيه سؤال واحد بس — سؤال حقيقي موجود على السيرفر بنصه وأرقامه
/// (`G4T1-AR-TF-003`) — عشان الصورة تبيّن النوع نفسه من غير أي تنقّل.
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
  StudentBalance _row() =>
      StudentBalance(grade: 4, balance: value, updatedAt: DateTime.utc(2026, 12, 20));
}

class _FakeAuth implements AuthRepository {
  @override
  Future<StudentSession?> restoreSession() async => StudentSession(
        token: 'shot-token',
        studentId: 'shot-student',
        displayName: 'طالب تجربة',
        grade: 4,
        signedInAt: DateTime.utc(2026, 12, 20),
      );
  @override
  Future<StudentSession> login(
          {required String name,
          required String number,
          required String pin}) async =>
      throw UnimplementedError();
  @override
  Future<void> signOut() async {}
}

/// السيرفر في الصورة: بيقول صح/غلط بالفهرس زي السيرفر الحقيقي بالظبط.
class _FakeSubmitter implements AttemptSubmitter {
  @override
  Future<AttemptOutcome> submit({
    required String token,
    required String questionId,
    required int hintsUsed,
    int? chosenIndex,
    String? writtenAnswer,
  }) async =>
      AttemptOutcome(
        saved: true,
        correct: chosenIndex == 0,
        points: chosenIndex == 0 ? 15 : 0,
        duplicate: false,
        capped: false,
      );
}

void main() {
  late ContentPack pack;
  late ContentPack choicePack;

  setUpAll(() async {
    final bundled = ContentPack.fromJson(
      jsonDecode(File('assets/content/content_pack.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    // السؤال ده منقول حرفيًا من البنك الحي (G4T1-AR-TF-003).
    pack = ContentPack(
      version: bundled.version,
      label: bundled.label,
      schemaVersion: bundled.schemaVersion,
      publishedAt: bundled.publishedAt,
      subjects: bundled.subjects,
      characters: bundled.characters,
      questions: [
        const Question(
          id: 'G4T1-AR-TF-003',
          subjectId: 'arabic',
          grade: 4,
          term: 1,
          unit: 'أنا وحدودي',
          lesson: 'نص الاستماع',
          difficulty: 2,
          prompt: 'من أسباب الأخطاء التي نقع فيها أننا لا نتحكم في انفعالاتنا حين نكون مندفعين.',
          options: ['صح', 'خطأ'],
          correctIndex: 0,
          explanation: 'التحكم في الانفعالات عند الاندفاع يقلل الأخطاء.',
          kind: QuestionKind.trueFalse,
        ),
      ],
    );
    // سؤال اختيار بثلاث بدائل — أقصر حالة في الاختيار، عشان نطمن إن الفراغ
    // الميت مش بيرجع لما البدائل قليلة.
    choicePack = ContentPack(
      version: bundled.version,
      label: bundled.label,
      schemaVersion: bundled.schemaVersion,
      publishedAt: bundled.publishedAt,
      subjects: bundled.subjects,
      characters: bundled.characters,
      questions: [
        const Question(
          id: 'G4T1-SS-CH-900',
          subjectId: 'social_studies',
          grade: 4,
          term: 1,
          unit: 'الوحدة الأولى',
          lesson: 'المدن والريف',
          difficulty: 1,
          prompt: 'أي مما يلي يعد من أمثلة المدن الساحلية في مصر؟',
          options: ['الإسكندرية', 'أسيوط', 'المنيا'],
          correctIndex: 0,
          explanation: 'الإسكندرية مدينة على ساحل البحر المتوسط.',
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

  testWidgets('tf: the question on screen, then answered', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        fileStoreProvider.overrideWithValue(
            FileStore(directory: Directory.systemTemp.createTempSync('tf'))),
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
          home: const RoundScreen(subjectName: 'عربي'),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final container =
        ProviderScope.containerOf(tester.element(find.byType(RoundScreen)));
    container.read(playControllerProvider.notifier).start(
          const PlayRequest(grade: 4, subjectId: 'arabic', term: 1),
        );
    await tester.pumpAndSettle();

    // تقديم الشخصية بيظهر أول مرة وبيمنع الشاشة: بنقفله قبل الصورة.
    final intro = find.text('يلا نبدأ');
    if (intro.evaluate().isNotEmpty) {
      await tester.tap(intro.first);
      await tester.pumpAndSettle();
    }

    // رسم الشخصية مش بيتحمّل لوحده في الاختبار.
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

    // الزرارين لازم يكونوا ظاهرين قبل أي إجابة.
    expect(find.text('صح'), findsWidgets);
    expect(find.text('خطأ'), findsWidgets);
    await _shoot(tester, '/downloads/tf_01_question.png');

    await tester.tap(find.text('صح').last);
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/tf_02_answered.png');
  });


  testWidgets('choice: a short question fills the screen too', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        fileStoreProvider.overrideWithValue(
            FileStore(directory: Directory.systemTemp.createTempSync('ch'))),
        authRepositoryProvider.overrideWithValue(_FakeAuth()),
        balanceRepositoryProvider.overrideWithValue(_FakeBalance()),
        attemptSubmitterProvider.overrideWithValue(_FakeSubmitter()),
        contentPackProvider.overrideWith((ref) async => choicePack),
        charactersProvider.overrideWith((ref) async => choicePack.characters),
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
          home: const RoundScreen(subjectName: 'دراسات'),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final container =
        ProviderScope.containerOf(tester.element(find.byType(RoundScreen)));
    container.read(playControllerProvider.notifier).start(
          const PlayRequest(grade: 4, subjectId: 'social_studies', term: 1),
        );
    await tester.pumpAndSettle();

    final intro = find.text('يلا نبدأ');
    if (intro.evaluate().isNotEmpty) {
      await tester.tap(intro.first);
      await tester.pumpAndSettle();
    }
    await tester.runAsync(() async {
      for (final c in choicePack.characters) {
        for (final mood in ['idle', 'happy', 'sad', 'thinking', 'celebrating']) {
          await precacheImage(
            AssetImage('assets/characters/${c.id}/$mood.png'),
            tester.element(find.byType(RoundScreen)),
          );
        }
      }
    });
    await tester.pumpAndSettle();

    expect(find.text('الإسكندرية'), findsOneWidget);
    await _shoot(tester, '/downloads/choice_01_question.png');
  });
}
