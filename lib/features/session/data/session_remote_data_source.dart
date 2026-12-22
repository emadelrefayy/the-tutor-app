import '../../../core/supabase/supabase_providers.dart';
import '../../../core/supabase/typed_client.dart';
import '../domain/session_models.dart';

/// كل النداءات اللي التطبيق بيعملها للسيشن.
///
/// مفيش أي حساب هنا: التصحيح والترتيب والوقت كله من السيرفر، والتطبيق
/// بيعرض اللي رجع. كده لاعب مش يقدر يزوّر نتيجة ولا يمدّد التايمر.
class SessionRemoteDataSource {
  SessionRemoteDataSource(this._rpc);

  final TypedRpc _rpc;

  /// إنشاء سيشن. `sourceSession` بيتحدد في الريماتش عشان نفس الأسئلة.
  Future<SessionInfo?> create({
    required String token,
    String? subject,
    int questionCount = 10,
    String? sourceSession,
  }) async {
    final data = await guardServerCall(() => _rpc.call<Object?>(
          'session_create',
          params: {
            'p_token': token,
            'p_subject': subject,
            'p_count': questionCount,
            'p_source': sourceSession,
          },
          parse: (data) => data,
        ));
    if (data is! Map) return null;
    final json = Map<String, dynamic>.from(data);
    if (SessionInfo.errorOf(json) != null) return null;
    return SessionInfo.fromJson(json);
  }

  /// الانضمام بكود. بيرجّع سبب الرفض زي ما السيرفر قاله (كود غلط، صف
  /// مختلف، السيشن بدأت أو خلصت، أو كامل) عشان الشاشة تقول السبب بالظبط.
  Future<SessionJoinOutcome> join({
    required String token,
    required String code,
  }) async {
    final data = await guardServerCall(() => _rpc.call<Object?>(
          'session_join',
          params: {'p_token': token, 'p_code': code},
          parse: (data) => data,
        ));
    if (data is! Map) {
      return const SessionJoinOutcome.error('not_found');
    }
    final json = Map<String, dynamic>.from(data);
    final error = SessionInfo.errorOf(json);
    if (error != null) {
      return SessionJoinOutcome.error(
        error,
        sessionGrade: (json['session_grade'] as num?)?.toInt(),
        studentGrade: (json['student_grade'] as num?)?.toInt(),
      );
    }
    return SessionJoinOutcome.info(SessionInfo.fromJson(json));
  }

  /// غرفة الانتظار: الأسماء وحالة السيشن.
  Future<SessionLobby?> lobby({required String token, required String code}) async {
    final data = await guardServerCall(() => _rpc.call<Object?>(
          'session_lobby',
          params: {'p_token': token, 'p_code': code},
          parse: (data) => data,
        ));
    if (data is! Map) return null;
    final json = Map<String, dynamic>.from(data);
    if (SessionInfo.errorOf(json) != null) return null;
    return SessionLobby.fromJson(json);
  }

  /// البدء (صاحب السيشن بس). بيرجّع وقت النهاية اللي السيرفر حدده.
  Future<DateTime?> start({required String token, required String code}) async {
    final data = await guardServerCall(() => _rpc.call<Object?>(
          'session_start',
          params: {'p_token': token, 'p_code': code},
          parse: (data) => data,
        ));
    if (data is! Map) return null;
    final endsAt = data['ends_at'];
    if (endsAt is! String) return null;
    return DateTime.tryParse(endsAt)?.toLocal();
  }

  /// حالة السيشن: الأسئلة وإجاباتي والوقت الباقي.
  Future<SessionState?> state({required String token, required String code}) async {
    final data = await guardServerCall(() => _rpc.call<Object?>(
          'session_state',
          params: {'p_token': token, 'p_code': code},
          parse: (data) => data,
        ));
    if (data is! Map) return null;
    final json = Map<String, dynamic>.from(data);
    if (SessionInfo.errorOf(json) != null) return null;
    return SessionState.fromJson(json);
  }

  /// إرسال إجابة واحدة. السيرفر بيرفض التكرار واللي بعد الوقت.
  Future<bool?> answer({
    required String token,
    required String code,
    required int position,
    required int chosen,
  }) async {
    final data = await guardServerCall(() => _rpc.call<Object?>(
          'session_answer',
          params: {
            'p_token': token,
            'p_code': code,
            'p_position': position,
            'p_chosen': chosen,
          },
          parse: (data) => data,
        ));
    if (data is! Map) return null;
    if (data['error'] != null) return null;
    return data['correct'] == true;
  }

  /// رصيد الجوالات (نقاط السيشن) للطالب.
  Future<SessionWallet?> wallet({required String token}) async {
    final data = await guardServerCall(() => _rpc.call<Object?>(
          'session_points_balance',
          params: {'p_token': token},
          parse: (data) => data,
        ));
    if (data is! Map) return null;
    return SessionWallet.fromJson(Map<String, dynamic>.from(data));
  }

  /// إنهاء السيشن والترتيب النهائي.
  Future<List<SessionStanding>> finish({required String token, required String code}) async {
    final data = await guardServerCall(() => _rpc.call<Object?>(
          'session_finish',
          params: {'p_token': token, 'p_code': code},
          parse: (data) => data,
        ));
    if (data is! Map) return const [];
    final standings = (data['standings'] as List?) ?? const [];
    return standings
        .whereType<Map>()
        .map((row) => SessionStanding.fromJson(Map<String, dynamic>.from(row)))
        .toList();
  }
}
