// الدخول الجديد: صفحة واحدة بتابين، والتسجيل بيطلع رقم دخول، و«أنا» بتعرضه.

import 'dart:convert';
import 'dart:io';

import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/l10n/strings.dart';
import 'package:exam_night/core/storage/file_store.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/features/auth/presentation/login_screen.dart';
import 'package:exam_night/features/balance/domain/balance_repository.dart';
import 'package:exam_night/features/balance/domain/student_balance.dart';
import 'package:exam_night/features/characters/presentation/characters_controller.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/content/presentation/content_pack_controller.dart';
import 'package:exam_night/features/home/presentation/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_auth.dart';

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

  testWidgets('صفحة الدخول فيها تابين: تسجيل جديد ودخول', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        authRepositoryProvider.overrideWithValue(FakeAuth()),
      ],
      child: const MaterialApp(home: LoginScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.text(Strings.loginTabSignUp), findsOneWidget);
    expect(find.text(Strings.loginTabSignIn), findsOneWidget);

    // تاب الدخول فيه التلاتة: الاسم + رقم الدخول + الباسورد.
    await tester.tap(find.text(Strings.loginTabSignIn));
    await tester.pumpAndSettle();
    expect(find.text(Strings.loginNumber), findsOneWidget);
    expect(find.text(Strings.loginPassword), findsOneWidget);
  });

  testWidgets('التسجيل بيطلع رقم الدخول للطالب', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        authRepositoryProvider.overrideWithValue(FakeAuth(loginNo: '445566')),
      ],
      child: const MaterialApp(home: LoginScreen()),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'طالب جديد');
    await tester.enterText(find.byType(TextFormField).at(1), 'pass1234');
    await tester.enterText(find.byType(TextFormField).at(2), 'pass1234');
    await tester.tap(find.text(Strings.signUpButton));
    await tester.pumpAndSettle();

    expect(find.text(Strings.signUpNoTitle), findsOneWidget);
    expect(find.text('445566'), findsWidgets);
  });

  testWidgets('«أنا» بتعرض رقم الدخول وتغيّر الباسورد', (tester) async {
    final pack = ContentPack.fromJson(
      jsonDecode(File('assets/content/content_pack.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final auth = FakeAuth(loginNo: '778899');
    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        fileStoreProvider.overrideWithValue(
            FileStore(directory: Directory.systemTemp.createTempSync('ac'))),
        authRepositoryProvider.overrideWithValue(auth),
        balanceRepositoryProvider.overrideWithValue(_Balance()),
        contentPackProvider.overrideWith((ref) async => pack),
        charactersProvider.overrideWith((ref) async => pack.characters),
      ],
      child: const MaterialApp(home: HomeScreen()),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('أنا').last);
    await tester.pumpAndSettle();

    expect(find.text(Strings.accountTitle), findsOneWidget);
    expect(find.text('778899'), findsOneWidget);

    await tester.tap(find.text(Strings.accountPassword));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'oldpass');
    await tester.enterText(find.byType(TextFormField).at(1), 'newpass1');
    await tester.tap(find.text(Strings.accountSave));
    await tester.pumpAndSettle();

    expect(auth.lastPassword, 'newpass1');
  });
}
