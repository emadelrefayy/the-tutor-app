// هيدر الصفحة الرئيسية: لازم يبان فيه وش الطالب واسمه وحاجاته من فوق.

import 'dart:convert';
import 'dart:io';

import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/storage/file_store.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/features/auth/domain/auth_repository.dart';
import 'package:exam_night/features/auth/domain/student_session.dart';
import 'package:exam_night/features/balance/domain/balance_repository.dart';
import 'package:exam_night/features/balance/domain/student_balance.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/content/presentation/content_pack_controller.dart';
import 'package:exam_night/features/characters/presentation/characters_controller.dart';
import 'package:exam_night/features/characters/presentation/avatar_controller.dart';
import 'package:exam_night/features/characters/presentation/student_avatar.dart';
import 'package:exam_night/features/home/presentation/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Auth implements AuthRepository {
  @override
  Future<StudentSession?> restoreSession() async => StudentSession(
        token: 't',
        studentId: 's',
        displayName: 'إيماد',
        grade: 4,
        signedInAt: DateTime.utc(2026, 12, 22),
      );
  @override
  Future<StudentSession> login({
    required String name,
    required String number,
    required String pin,
  }) async =>
      throw UnimplementedError();
  @override
  Future<void> signOut() async {}
}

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
      grade: grade, balance: 480, updatedAt: DateTime.utc(2026, 12, 22));
}

void main() {
  // الخط الحقيقي، وإلا الخط الافتراضي في الاختبار أعرض فبيزيغ الكلام.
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

  testWidgets('هيدر الرئيسية فيه الوش والاسم والصف والنقط', (tester) async {
    final pack = ContentPack.fromJson(
      jsonDecode(File('assets/content/content_pack.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        fileStoreProvider.overrideWithValue(
            FileStore(directory: Directory.systemTemp.createTempSync('hh'))),
        authRepositoryProvider.overrideWithValue(_Auth()),
        balanceRepositoryProvider.overrideWithValue(_Balance()),
        contentPackProvider.overrideWith((ref) async => pack),
        charactersProvider.overrideWith((ref) async => pack.characters),
      ],
      child: const MaterialApp(home: HomeScreen()),
    ));
    await tester.pumpAndSettle();

    // الوش: صورة الشخصية اللي الطالب اختارها (أو أول شخصية لو لسه ما اختارش).
    expect(find.byType(StudentAvatar), findsWidgets);
    expect(find.textContaining('إيماد'), findsWidgets);
    expect(find.textContaining('الصف الرابع'), findsWidgets);
    expect(find.textContaining('نقطة'), findsWidgets);
  });

  testWidgets('«صورتي» في تاب أنا بتغيّر صورة الطالب', (tester) async {
    final pack = ContentPack.fromJson(
      jsonDecode(File('assets/content/content_pack.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        fileStoreProvider.overrideWithValue(
            FileStore(directory: Directory.systemTemp.createTempSync('hp'))),
        authRepositoryProvider.overrideWithValue(_Auth()),
        balanceRepositoryProvider.overrideWithValue(_Balance()),
        contentPackProvider.overrideWith((ref) async => pack),
        charactersProvider.overrideWith((ref) async => pack.characters),
      ],
      child: const MaterialApp(home: HomeScreen()),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('أنا').last);
    await tester.pumpAndSettle();

    // الكارت موجود، وفيه كل الشخصيات، والمختارة واحدة بس.
    expect(find.text('صورتي'), findsOneWidget);
    final container =
        ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));
    expect(container.read(avatarProvider), isNull);

    // نختار «روما» من الكارت، والاختيار لازم يتحفظ.
    await tester.tap(find.text('روما').first);
    await tester.pumpAndSettle();
    expect(container.read(avatarProvider), 'roma');
  });
}
