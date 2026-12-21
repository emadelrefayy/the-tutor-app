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
import 'package:exam_night/features/characters/presentation/character_view.dart';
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

/// صورة الشخصية في كارت السؤال: قبل/بعد، لايت ودارك.
///
/// السؤالان منقولان حرفيًا من البنك الحي: `G4T1-AR-TF-003` (صح/خطأ) و
/// `G4T1-AR-001` (اختيار)، ومادة العربي شخصيتها سليم.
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
      grade: 4, balance: 500, updatedAt: DateTime.utc(2026, 12, 21));
}

class _FakeAuth implements AuthRepository {
  @override
  Future<StudentSession?> restoreSession() async => StudentSession(
        token: 'shot-token',
        studentId: 'shot-student',
        displayName: 'طالب تجربة',
        grade: 4,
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
        studentId: 'shot-student',
        displayName: name,
        grade: 4,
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
  late ContentPack deenPack;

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
          id: 'G4T1-AR-TF-003',
          subjectId: 'arabic',
          grade: 4,
          term: 1,
          unit: 'أنا وحدودي',
          lesson: 'نص الاستماع',
          difficulty: 2,
          prompt:
              'من أسباب الأخطاء التي نقع فيها أننا لا نتحكم في انفعالاتنا حين نكون مندفعين.',
          options: ['صح', 'خطأ'],
          correctIndex: 0,
          explanation: 'التحكم في الانفعالات عند الاندفاع يقلل الأخطاء.',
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
          id: 'G4T1-AR-001',
          subjectId: 'arabic',
          grade: 4,
          term: 1,
          unit: 'أنا وحلمي',
          lesson: 'الدرس الأول (الاستماع): كلّ منا له حلم',
          difficulty: 1,
          prompt: 'ما الفكرة العامة لنص الاستماع (كل منا له حلم)؟',
          options: [
            'الرياضة هي الطريق الوحيد للنجاح',
            'الأحلام تتحقق بالجلوس والانتظار',
            'الحلم فكرة كبيرة نريد أن نحققها يوما ما',
            'الحلم كلام نقوله ولا نفعل شيئا',
          ],
          correctIndex: 2,
          explanation: 'الحلم فكرة كبيرة نريد أن نحققها يوما ما.',
        ),
      ],
    );

    // التربية الدينية: شخصية سليم بالزي الأزهري (salim_azhar)، والسؤال منقول
    // حرفيًا من البنك الحي (G4T1-RE-001).
    deenPack = ContentPack(
      version: bundled.version,
      label: bundled.label,
      schemaVersion: bundled.schemaVersion,
      publishedAt: bundled.publishedAt,
      subjects: bundled.subjects,
      characters: bundled.characters,
      questions: [
        const Question(
          id: 'G4T1-RE-001',
          subjectId: 'islamic_religion',
          grade: 4,
          term: 1,
          unit: 'الدِّين والكَرَم',
          lesson: 'الإيمان بالرُّسُل',
          difficulty: 1,
          prompt: 'دعا جميع الرسل لعبادة الله (تعالى) وحده.',
          options: ['صح', 'خطأ'],
          correctIndex: 0,
          explanation: 'الرسل بشر اصطفاهم الله ليدعوا الناس إلى عبادته وحده.',
          kind: QuestionKind.trueFalse,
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

  Future<void> pumpRound(WidgetTester tester, ContentPack pack, ThemeData theme,
      String out,
      {String subjectId = 'arabic', String subjectName = 'عربي'}) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        fileStoreProvider.overrideWithValue(
            FileStore(directory: Directory.systemTemp.createTempSync('pt'))),
        authRepositoryProvider.overrideWithValue(_FakeAuth()),
        balanceRepositoryProvider.overrideWithValue(_FakeBalance()),
        contentPackProvider.overrideWith((ref) async => pack),
        charactersProvider.overrideWith((ref) async => pack.characters),
        attemptSubmitterProvider.overrideWithValue(_FakeSubmitter()),
      ],
      child: RepaintBoundary(
        key: const ValueKey('shot-root'),
        child: MaterialApp(
          theme: theme,
          locale: const Locale('ar'),
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: RoundScreen(subjectName: subjectName),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final container =
        ProviderScope.containerOf(tester.element(find.byType(RoundScreen)));
    container.read(playControllerProvider.notifier).start(
          PlayRequest(grade: 4, subjectId: subjectId, term: 1),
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
    // الشخصية لازم تكون على الشاشة قبل الصورة: الصورة هي الدليل.
    expect(find.byType(CharacterView), findsWidgets);
    await _shoot(tester, out);
  }

  testWidgets('tf light', (tester) async {
    await pumpRound(tester, tfPack, AppTheme.light(), '/downloads/p_tf_light.png');
  });
  testWidgets('tf dark', (tester) async {
    await pumpRound(tester, tfPack, AppTheme.dark(), '/downloads/p_tf_dark.png');
  });
  testWidgets('mc light', (tester) async {
    await pumpRound(
        tester, choicePack, AppTheme.light(), '/downloads/p_mc_light.png');
  });
  testWidgets('mc dark', (tester) async {
    await pumpRound(
        tester, choicePack, AppTheme.dark(), '/downloads/p_mc_dark.png');
  });
  testWidgets('deen light', (tester) async {
    await pumpRound(tester, deenPack, AppTheme.light(),
        '/downloads/p_deen_light.png',
        subjectId: 'islamic_religion', subjectName: 'تربية دينية');
  });
  testWidgets('deen dark', (tester) async {
    await pumpRound(tester, deenPack, AppTheme.dark(),
        '/downloads/p_deen_dark.png',
        subjectId: 'islamic_religion', subjectName: 'تربية دينية');
  });
}
