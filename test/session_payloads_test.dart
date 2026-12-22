import 'dart:convert';
import 'dart:io';

import 'package:exam_night/features/session/domain/session_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// الاختبار ده بيقرأ ردود حقيقية جاية من دوال السيشن على Postgres محلي
/// (نفس أسماء الجداول والدوال اللي في supabase/migrations)، وبيتأكد إن
/// الموديلات في التطبيق بتفهمها. لو الشكل اتغيّر في السيرفر، الاختبار ده
/// هو أول حاجة هتقع.
void main() {
  late Map<String, dynamic> p;

  setUpAll(() {
    final file = File('test/fixtures/session_payloads.json');
    p = Map<String, dynamic>.from(
      jsonDecode(file.readAsStringSync()) as Map,
    );
  });

  test('رد الإنشاء والانضمام بيتقرا صح', () {
    final created = SessionInfo.fromJson(Map<String, dynamic>.from(p['create'] as Map));
    expect(created.code, hasLength(6));
    expect(created.status, 'lobby');
    expect(created.questionCount, 10);
    expect(created.durationSeconds, greaterThan(0));

    final joined = SessionInfo.fromJson(Map<String, dynamic>.from(p['join'] as Map));
    // الكود لازم يرجع في الانضمام كمان، عشان اللاعب يكمل بيه.
    expect(joined.code, created.code);
    expect(joined.sessionId, created.sessionId);
  });

  test('غرفة الانتظار فيها اللاعبين وصاحب السيشن', () {
    final lobby = SessionLobby.fromJson(Map<String, dynamic>.from(p['lobby'] as Map));
    expect(lobby.isHost, isTrue);
    expect(lobby.players.length, 2);
    expect(lobby.players.first.name, isNotEmpty);
    expect(lobby.questionCount, 10);
  });

  test('حالة اللعب فيها الأسئلة والوقت', () {
    final state = SessionState.fromJson(Map<String, dynamic>.from(p['state_running'] as Map));
    expect(state.isRunning, isTrue);
    expect(state.isFinished, isFalse);
    expect(state.questions, isNotEmpty);
    expect(state.secondsLeft, greaterThan(0));
    expect(state.questions.first.options.length, greaterThanOrEqualTo(2));
    expect(state.questions.first.position, greaterThan(0));
  });

  test('الإجابات المسجّلة بترجع بنفس الترتيب', () {
    final state = SessionState.fromJson(Map<String, dynamic>.from(p['state_after'] as Map));
    expect(state.answers.length, 3);
    expect(state.answers.map((a) => a.position).toList(), [1, 2, 3]);
    expect(state.myCorrect, 3);
    expect(state.myScore, greaterThan(0));
  });

  test('إعادة الإجابة على نفس السؤال مرفوضة', () {
    final again = Map<String, dynamic>.from(p['answer_again'] as Map);
    expect(again['error'], 'already_answered');
  });

  test('الترتيب النهائي مرتب بالنقط', () {
    final finish = Map<String, dynamic>.from(p['finish'] as Map);
    final rows = (finish['standings'] as List)
        .map((r) => SessionStanding.fromJson(Map<String, dynamic>.from(r as Map)))
        .toList();
    expect(rows.length, 2);
    expect(rows.first.rank, 1);
    expect(rows.first.score, greaterThanOrEqualTo(rows.last.score));
  });

  test('الريماتش بيفتح سيشن جديدة بنفس عدد الأسئلة', () {
    final rematch = SessionInfo.fromJson(Map<String, dynamic>.from(p['rematch'] as Map));
    final created = SessionInfo.fromJson(Map<String, dynamic>.from(p['create'] as Map));
    expect(rematch.code, isNot(created.code));
    expect(rematch.questionCount, created.questionCount);
  });

  test('الريماتش بيلعب نفس أسئلة السيشن الأصلية بالظبط', () {
    final original = SessionState.fromJson(
      Map<String, dynamic>.from(p['state_running'] as Map),
    );
    final rematch = SessionState.fromJson(
      Map<String, dynamic>.from(p['rematch_state'] as Map),
    );
    expect(
      rematch.questions.map((q) => q.id).toList(),
      original.questions.map((q) => q.id).toList(),
    );
  });

  test('رصيد نقاط السيشن منفصل وبيتقري', () {
    final points = Map<String, dynamic>.from(p['points'] as Map);
    expect(points['points'], isA<num>());
    expect(points['sessions_played'], isA<num>());
  });
}
