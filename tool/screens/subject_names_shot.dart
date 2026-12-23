// أسماء المواد في الشاشتين: الحكومة (عربي) واللغات (إنجليزي).
//
//   flutter test tool/screens/subject_names_shot.dart
//
// بيطلع أربع صور في /downloads/: كارت مواد الصف في الحالتين، وشاشة السيشن
// في الحالتين. نفس الشاشات الحقيقية بنفس الثيم والخط.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/storage/file_store.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/features/auth/domain/auth_repository.dart';
import 'package:exam_night/features/auth/domain/student_account.dart';
import 'package:exam_night/features/auth/domain/student_session.dart';
import 'package:exam_night/features/balance/domain/balance_repository.dart';
import 'package:exam_night/features/balance/presentation/balance_controller.dart';
import 'package:exam_night/features/balance/domain/student_balance.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/content/domain/subject_catalog.dart';
import 'package:exam_night/features/content/presentation/content_pack_controller.dart';
import 'package:exam_night/features/characters/presentation/avatar_controller.dart';
import 'package:exam_night/features/characters/presentation/characters_controller.dart';
import 'package:exam_night/features/home/presentation/home_screen.dart';
import 'package:exam_night/features/play/domain/attempt_outcome.dart';
import 'package:exam_night/features/school/domain/school_type.dart';
import 'package:exam_night/features/school/presentation/school_type_controller.dart';
import 'package:exam_night/features/session/presentation/session_screens.dart';
import 'package:exam_night/features/play/domain/play_request.dart';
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
  Future<StudentSession?> restoreSession() async => StudentSession(
        token: 'shot-token',
        studentId: 'shot-student',
        displayName: 'إيماد',
        grade: 4,
        loginNo: '42',
        schoolType: 'government',
        signedInAt: DateTime.utc(2026, 12, 22),
      );
  @override
  Future<StudentSession> signUp({
    required String name,
    required String password,
    required int grade,
    required String schoolType,
  }) async =>
      throw UnimplementedError();
  @override
  Future<StudentSession> signIn({
    required String name,
    required String loginNo,
    required String password,
  }) async =>
      throw UnimplementedError();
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

Future<void> _precacheSubjectIcons(WidgetTester tester, Finder root) async {
  // أيقونات المواد بقت صور (رمز بس في حلة مدورة)، ولازم تتحمّل قبل
  // الصورة وإلا بتطلع فاضية.
  await tester.runAsync(() async {
    for (final id in subjectCatalog.keys) {
      final asset = subjectIconAsset(id);
      if (asset == null) continue;
      await precacheImage(AssetImage(asset), tester.element(root));
    }
  });
  await tester.pumpAndSettle();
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

  setUpAll(() async {
    pack = ContentPack.fromJson(
      jsonDecode(File('assets/content/content_pack.json').readAsStringSync())
          as Map<String, dynamic>,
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

  Future<void> pumpHome(WidgetTester tester, ThemeData theme, String out,
      {bool openMeTab = false, bool scrollToTerms = false, SchoolType? school}) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    tester.view.physicalSize = const Size(1170, 4200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        fileStoreProvider.overrideWithValue(
            FileStore(directory: Directory.systemTemp.createTempSync('hs'))),
        authRepositoryProvider.overrideWithValue(_ShotAuth()),
        balanceRepositoryProvider.overrideWithValue(_FakeBalance()),
        contentPackProvider.overrideWith((ref) async => pack),
        charactersProvider.overrideWith((ref) async => pack.characters),
        attemptSubmitterProvider.overrideWithValue(_FakeSubmitter()),
        schoolTypeProvider.overrideWithValue(school),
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
          home: const HomeScreen(),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // صور الشخصيات لازم تكون محمّلة قبل الصورة، وإلا الوش بيطلع مربع فاضي.
    await tester.runAsync(() async {
      for (final c in pack.characters) {
        await precacheImage(
          AssetImage('assets/characters/${c.id}/avatar.png'),
          tester.element(find.byType(HomeScreen)),
        );
      }
    });
    await tester.pumpAndSettle();
    // الرصيد بيتقري أول ما الكونترولر يتعمل؛ في الاختبار الجلسة بتوصل بعد أول
    // بناء، فبنعيد تشغيله بعد ما الجلسة ثبتت عشان الصورة تطلع برصيد حقيقي.
    final container =
        ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));
    container.invalidate(balanceControllerProvider);
    // وش سليم، زي أيقونة التطبيق، بدل أول شخصية في البنك.
    await container.read(avatarProvider.notifier).choose('salim');
    await tester.pumpAndSettle();
    if (openMeTab) {
      await tester.tap(find.text('أنا').last);
      await tester.pumpAndSettle();
    }
    if (scrollToTerms) {
      // كارت المواد تحت الهيدر، فبننزل له عشان الصورة توريه.
      await tester.scrollUntilVisible(
        find.text('الترم الأول'),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      // ننزّل شوية كمان عشان الزرارين يبانوا كاملين تحت بعض.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 140));
      await tester.pumpAndSettle();
    }
    await _precacheSubjectIcons(tester, find.byType(MaterialApp).first);
    await _shoot(tester, out);
  }

  Future<void> pumpSession(WidgetTester tester, ThemeData theme, String out,
      SchoolType school) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        fileStoreProvider.overrideWithValue(
            FileStore(directory: Directory.systemTemp.createTempSync('sn'))),
        authRepositoryProvider.overrideWithValue(_ShotAuth()),
        balanceRepositoryProvider.overrideWithValue(_FakeBalance()),
        contentPackProvider.overrideWith((ref) async => pack),
        charactersProvider.overrideWith((ref) async => pack.characters),
        attemptSubmitterProvider.overrideWithValue(_FakeSubmitter()),
        schoolTypeProvider.overrideWithValue(school),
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
          home: const SessionScreen(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    // نفتح قائمة «المادة» عشان الأسماء تبان كلها في صورة واحدة.
    await tester.tap(find.text('كل المواد'));
    await tester.pumpAndSettle();
    await _precacheSubjectIcons(tester, find.byType(MaterialApp).first);
    await _shoot(tester, out);
  }

  testWidgets('كارت المواد — حكومة', (tester) async {
    await pumpHome(tester, AppTheme.light(), '/downloads/names_gov_home.png',
        scrollToTerms: true, school: SchoolType.government);
  });

  testWidgets('كارت المواد — لغات', (tester) async {
    await pumpHome(tester, AppTheme.light(), '/downloads/names_lang_home.png',
        scrollToTerms: true, school: SchoolType.language);
  });

  testWidgets('شاشة السيشن — حكومة', (tester) async {
    await pumpSession(tester, AppTheme.light(),
        '/downloads/names_gov_session.png', SchoolType.government);
  });

  testWidgets('شاشة السيشن — لغات', (tester) async {
    await pumpSession(tester, AppTheme.light(),
        '/downloads/names_lang_session.png', SchoolType.language);
  });
}
