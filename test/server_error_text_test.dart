// الطالب ما يشوفش نص تقني: لا AppFailure ولا مسار ملف من supabase_flutter.
import 'package:exam_night/core/errors/server_error_log.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('رسالة الشبكة عربية وقصيرة من غير تفاصيل', () {
    final msg = logServerError(
        'AppFailure(FailureCode.network, detail: SocketException)');
    expect(msg, contains('النت'));
    expect(msg.contains('AppFailure'), isFalse);
    expect(msg.contains('Socket'), isFalse);
  });

  test('تفاصيل الخطأ بتتسجل للمطوّر', () {
    appLastErrors.clear();
    logServerError(
        'Failed assertion: package:supabase_flutter/src/supabase.dart line 46');
    expect(appLastErrors, isNotEmpty);
    expect(appLastErrors.last, contains('supabase_flutter'));
  });

  test('رسالة الجلسة المنتهية مختلفة عن مشكلة عامة', () {
    expect(userServerMessage('unauthenticated'), contains('سجّل دخول'));
    expect(userServerMessage('weird'), contains('جرّب تاني'));
  });
}
