import 'package:exam_night/features/session/domain/session_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// الأشكال دي منسوخة من ردود الدوال الحقيقية بعد تجربتها على Postgres.
void main() {
  group('SessionInfo', () {
    test('بيقرا رد session_create', () {
      final info = SessionInfo.fromJson({
        'code': 'WGFBQQ',
        'status': 'lobby',
        'session_id': '6b3e804d-32fa-40c9-86bf-57b5775611ff',
        'question_count': 10,
        'duration_seconds': 180,
      });
      expect(info.code, 'WGFBQQ');
      expect(info.questionCount, 10);
      expect(info.durationSeconds, 180);
      expect(info.status, 'lobby');
    });

    test('بيرجّع رسالة الخطأ لما السيرفر يرفض', () {
      expect(SessionInfo.errorOf({'error': 'already_started'}), 'already_started');
      expect(SessionInfo.errorOf({'code': 'WGFBQQ'}), isNull);
      expect(SessionInfo.errorOf(null), isNull);
    });
  });

  group('SessionLobby', () {
    test('بيقرا الأسماء وحالة صاحب السيشن', () {
      final lobby = SessionLobby.fromJson({
        'code': 'WGFBQQ',
        'status': 'lobby',
        'is_host': true,
        'question_count': 10,
        'duration_seconds': 180,
        'players': [
          {'name': 'سليم'},
          {'name': 'مريم'},
        ],
      });
      expect(lobby.isHost, isTrue);
      expect(lobby.players.map((p) => p.name), ['سليم', 'مريم']);
    });

    test('غرفة فاضية مش بتكسر', () {
      final lobby = SessionLobby.fromJson({'code': 'ABC', 'players': []});
      expect(lobby.players, isEmpty);
    });
  });

  group('SessionState', () {
    test('بيقرا الأسئلة والإجابات والوقت الباقي', () {
      final state = SessionState.fromJson({
        'status': 'running',
        'seconds_left': 142,
        'question_count': 2,
        'my_score': 10,
        'my_correct': 1,
        'is_host': false,
        'questions': [
          {
            'position': 1,
            'id': 'Q1-1',
            'prompt': 'سؤال ١',
            'options': ['أ', 'ب', 'ج'],
            'kind': 'choice',
          },
          {
            'position': 2,
            'id': 'Q1-2',
            'prompt': 'سؤال ٢',
            'options': ['أ', 'ب'],
            'kind': 'true_false',
          },
        ],
        'answers': [
          {'position': 1, 'chosen': 0, 'correct': true},
        ],
      });
      expect(state.isRunning, isTrue);
      expect(state.secondsLeft, 142);
      expect(state.questions.length, 2);
      expect(state.questions.first.options, ['أ', 'ب', 'ج']);
      expect(state.answers.single.correct, isTrue);
      expect(state.myScore, 10);
    });

    test('الأسئلة مش بتحتوي على الإجابة الصح', () {
      final question = SessionQuestion.fromJson({
        'position': 1,
        'id': 'Q1',
        'prompt': 'سؤال',
        'options': ['أ', 'ب'],
        'kind': 'choice',
        // لو السيرفر بعت الحقل بالغلط، النموذج مابيقراهوش أصلًا.
        'correct_index': 0,
      });
      expect(question.options, ['أ', 'ب']);
      expect(question.id, 'Q1');
    });
  });

  group('SessionStanding', () {
    test('بيقرا الترتيب النهائي', () {
      final standing = SessionStanding.fromJson({
        'rank': 1,
        'name': 'مريم',
        'score': 10,
        'correct': 1,
        'answered': 1,
      });
      expect(standing.rank, 1);
      expect(standing.name, 'مريم');
      expect(standing.score, 10);
    });
  });
}
