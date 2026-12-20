import 'package:exam_night/features/auth/domain/auth_repository.dart';
import 'package:exam_night/features/auth/domain/student_session.dart';
import 'package:exam_night/features/auth/presentation/login_screen.dart';
import 'package:exam_night/features/characters/domain/character.dart';
import 'package:exam_night/features/characters/presentation/character_view.dart';
import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/core/l10n/strings.dart';
import 'package:exam_night/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuth implements AuthRepository {
  @override
  Future<StudentSession?> restoreSession() async => null;

  @override
  Future<StudentSession> login({
    required String name,
    required String number,
    required String pin,
  }) async {
    return StudentSession(
      token: 'token',
      studentId: 'student',
      displayName: name,
      grade: 3,
      signedInAt: DateTime.utc(2026, 12, 18),
    );
  }

  @override
  Future<void> signOut() async {}
}

void main() {
  testWidgets('the login screen renders in Arabic, right to left',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(_FakeAuth())],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          builder: (context, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(Strings.loginTitle), findsOneWidget);
    expect(find.text(Strings.loginButton), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(3));
  });

  testWidgets('the teacher dashboard opens from the login screen by long press',
      (tester) async {
    // الطالب مش محتاج يشوف حاجة: مفيش زرار ولا كلمة. الضغط المطوّل على النجمة
    // بيفتح الشاشة، والشاشة نفسها بتطلب المفتاح قبل ما تعرض أي بيانات.
    SharedPreferences.setMockInitialValues({});
    final store = await KeyValueStore.open();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_FakeAuth()),
          keyValueStoreProvider.overrideWithValue(store),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(Strings.dashboardTitle), findsNothing);
    await tester.longPress(find.byIcon(Icons.star_rounded));
    await tester.pumpAndSettle();

    expect(find.text(Strings.dashboardTitle), findsOneWidget);
    expect(find.text(Strings.dashboardKeyLabel), findsWidgets);
  });

  testWidgets('a character draws in every mood with no art file present',
      (tester) async {
    const character = Character(
      id: 'roma',
      name: 'روما',
      subject: 'english',
      personality: '',
      art: {
        CharacterMood.idle: 'assets/characters/roma_idle.png',
        CharacterMood.happy: 'assets/characters/roma_happy.png',
      },
      animations: {},
    );

    for (final mood in CharacterMood.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: CharacterView(character: character, mood: mood),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 10));
      expect(tester.takeException(), isNull);
    }
  });
}
