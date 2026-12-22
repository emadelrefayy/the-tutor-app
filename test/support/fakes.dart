// بدائل مشتركة للتستات والهارنس: نسخة واحدة على الواجهة الحالية.
//
// كل شاشة في التطبيق بتقرا من providers؛ في التست بنحط بدائل ثابتة عشان
// الشاشة تبني من غير سيرفر ومن غير SharedPreferences حقيقية.
import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/features/auth/domain/auth_repository.dart';
import 'package:exam_night/features/auth/domain/student_account.dart';
import 'package:exam_night/features/auth/domain/student_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// جلسة ثابتة: طالب في الصف الرابع.
final testSession = StudentSession(
  token: 'test-token',
  studentId: 'student-1',
  displayName: 'إيماد',
  grade: 4,
  loginNo: '42',
  schoolType: 'government',
  signedInAt: DateTime(2026, 12, 22),
);

/// بديل [AuthRepository] بيرجّع نفس الجلسة على طول.
class FakeAuth implements AuthRepository {
  @override
  Future<StudentSession?> restoreSession() async => testSession;

  @override
  Future<StudentSession> signUp({
    required String name,
    required String password,
    required int grade,
    required String schoolType,
  }) async =>
      testSession;

  @override
  Future<StudentSession> signIn({
    required String name,
    required String loginNo,
    required String password,
  }) async =>
      testSession;

  @override
  Future<StudentAccount> myAccount(String token) async =>
      const StudentAccount(displayName: 'إيماد', grade: 4, loginNo: '42');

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
      testSession;

  @override
  Future<void> signOut() async {}
}

/// مخزن قيم في الذاكرة بدل SharedPreferences الحقيقية.
Future<KeyValueStore> testStore() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  return KeyValueStore.open();
}

/// يشغّل تطبيق كامل ببدائل جاهزة، ويرجّع مفتاح الـNavigator للتنقّل في التست.
Future<GlobalKey<NavigatorState>> pumpTestApp(
  WidgetTester tester, {
  required Widget home,
  KeyValueStore? store,
  List<Override> extra = const [],
}) async {
  final kv = store ?? await testStore();
  final navKey = GlobalKey<NavigatorState>();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      keyValueStoreProvider.overrideWithValue(kv),
      authRepositoryProvider.overrideWithValue(FakeAuth()),
      ...extra,
    ],
    child: MaterialApp(navigatorKey: navKey, home: home),
  ));
  await tester.pumpAndSettle();
  return navKey;
}
