import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/session_remote_data_source.dart';
import '../domain/session_models.dart';

/// مصدر بيانات السيشن للتطبيق كله.
final sessionDataSourceProvider = Provider<SessionRemoteDataSource>((ref) {
  return SessionRemoteDataSource(ref.watch(typedRpcProvider));
});

/// مرحلة السيشن اللي الشاشة بتعرضها.
enum SessionPhase { idle, lobby, playing, result }

/// حالة السيشن عند اللاعب.
class SessionUiState {
  const SessionUiState({
    this.phase = SessionPhase.idle,
    this.code = '',
    this.sessionId = '',
    this.isHost = false,
    this.players = const [],
    this.questionCount = 0,
    this.durationSeconds = 0,
    this.state,
    this.standings = const [],
    this.wallet,
    this.error,
    this.busy = false,
    this.syncedAt,
  });

  final SessionPhase phase;
  final String code;
  final String sessionId;
  final bool isHost;
  final List<SessionPlayer> players;
  final int questionCount;
  final int durationSeconds;
  final SessionState? state;
  final List<SessionStanding> standings;
  final SessionWallet? wallet;
  final String? error;
  final bool busy;

  /// آخر لحظة اتقرأت فيها الحالة من السيرفر. الشاشة بتعدّ محليًا من
  /// اللحظة دي لحد الـ poll الجاي، فالتايمر بيتحرك كل ثانية من غير نت.
  final DateTime? syncedAt;

  SessionUiState copyWith({
    SessionPhase? phase,
    String? code,
    String? sessionId,
    bool? isHost,
    List<SessionPlayer>? players,
    int? questionCount,
    int? durationSeconds,
    SessionState? state,
    List<SessionStanding>? standings,
    SessionWallet? wallet,
    String? error,
    bool? busy,
    DateTime? syncedAt,
    bool clearError = false,
  }) {
    return SessionUiState(
      phase: phase ?? this.phase,
      code: code ?? this.code,
      sessionId: sessionId ?? this.sessionId,
      isHost: isHost ?? this.isHost,
      players: players ?? this.players,
      questionCount: questionCount ?? this.questionCount,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      state: state ?? this.state,
      standings: standings ?? this.standings,
      wallet: wallet ?? this.wallet,
      error: clearError ? null : (error ?? this.error),
      busy: busy ?? this.busy,
      syncedAt: syncedAt ?? this.syncedAt,
    );
  }
}

/// بيدير السيشن من أول ما تتفتح لحد الترتيب النهائي.
///
/// القاعدة: مفيش أي حساب محلي. الوقت والتصحيح والترتيب كلهم من السيرفر،
/// والتطبيق بيسأل بانتظام (polling) عشان يعرف الحالة.
class SessionController extends StateNotifier<SessionUiState> {
  SessionController(this._ref) : super(const SessionUiState());

  final Ref _ref;
  Timer? _poll;

  /// مؤقت بيضرب في آخر نافذة السؤال الحالي بالظبط، عشان السؤال الجاي
  /// يظهر في نفس الثانية عند الكل من غير ما نفضل نسأل كل ثانية.
  Timer? _window;

  String? get _token => _ref.read(currentSessionProvider)?.token;

  /// إنشاء سيشن جديدة وفتح غرفة الانتظار.
  Future<void> create({String? subject, int questionCount = 10}) async {
    final token = _token;
    if (token == null) return;
    state = state.copyWith(busy: true, clearError: true);
    final info = await _ref.read(sessionDataSourceProvider).create(
          token: token,
          subject: subject,
          questionCount: questionCount,
        );
    if (info == null) {
      state = state.copyWith(busy: false, error: 'مش قادر أفتح السيشن');
      return;
    }
    state = state.copyWith(
      busy: false,
      phase: SessionPhase.lobby,
      code: info.code,
      sessionId: info.sessionId,
      isHost: true,
      questionCount: info.questionCount,
      durationSeconds: info.durationSeconds,
    );
    _startPolling();
  }

  /// رسالة الرفض بالكلام اللي الطالب يفهمه، مش «غير مسموح».
  String _joinErrorText(SessionJoinOutcome outcome) {
    switch (outcome.error) {
      case 'wrong_grade':
        final mine = outcome.studentGrade;
        final theirs = outcome.sessionGrade;
        if (mine != null && theirs != null) {
          return 'السيشن ده للصف ${Strings.gradeName(theirs)}، انت في ${Strings.gradeName(mine)}';
        }
        return 'السيشن ده لصف تاني';
      case 'ended':
        return 'السيشن ده خلص — اطلب كود جديد';
      case 'already_started':
        return 'السيشن بدأ خلاص — استنى الجولة الجاية';
      case 'full':
        return 'السيشن كامل (٣٠ لاعب)';
      default:
        return 'مفيش سيشن بالكود ده — اتأكد من الحروف';
    }
  }

  /// الانضمام بكود.
  Future<void> join(String code) async {
    final token = _token;
    if (token == null) return;
    state = state.copyWith(busy: true, clearError: true);
    final outcome =
        await _ref.read(sessionDataSourceProvider).join(token: token, code: code);
    final info = outcome.info;
    if (info == null) {
      state = state.copyWith(
        busy: false,
        error: _joinErrorText(outcome),
      );
      return;
    }
    state = state.copyWith(
      busy: false,
      phase: SessionPhase.lobby,
      // لو السيرفر مارجّعش الكود، بنستخدم اللي الطالب كتبه.
      code: info.code.isEmpty ? code.toUpperCase() : info.code,
      sessionId: info.sessionId,
      isHost: false,
      questionCount: info.questionCount,
      durationSeconds: info.durationSeconds,
    );
    _startPolling();
  }

  /// البدء (صاحب السيشن بس).
  Future<void> start() async {
    final token = _token;
    if (token == null || state.code.isEmpty) return;
    await _ref.read(sessionDataSourceProvider).start(token: token, code: state.code);
    await refresh();
  }

  /// إرسال إجابة واحدة.
  Future<void> answer({required int position, required int chosen}) async {
    final token = _token;
    if (token == null || state.code.isEmpty) return;
    // الإجابة ممكن تفشل لو النت قطع في اللحظة الحرجة، فبنجرّب ٣ مرات
    // بتباعد قصير قبل ما نسيبها. السيرفر بيحسب أول إجابة بس، فالتكرار آمن.
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        await _ref.read(sessionDataSourceProvider).answer(
              token: token,
              code: state.code,
              position: position,
              chosen: chosen,
            );
        break;
      } catch (_) {
        if (attempt == 2) {
          state = state.copyWith(error: 'الإجابة ما وصلتش — بنحاول تاني');
          await refresh();
          return;
        }
        await Future<void>.delayed(Duration(seconds: attempt + 1));
      }
    }
    await refresh();
  }

  /// تحديث الحالة من السيرفر.
  Future<void> refresh() async {
    final token = _token;
    if (token == null || state.code.isEmpty) return;

    final data = _ref.read(sessionDataSourceProvider);
    final snapshot = await data.state(token: token, code: state.code);
    if (snapshot == null) return;

    if (snapshot.isFinished) {
      final standings = await data.finish(token: token, code: state.code);
      // رصيد الجوالات منفصل عن نقاط اللعب الفردي، فبيتجاب لوحده.
      final wallet = await data.wallet(token: token);
      _stopPolling();
      state = state.copyWith(
        phase: SessionPhase.result,
        standings: standings,
        wallet: wallet,
        state: snapshot,
      );
      return;
    }

    if (snapshot.isRunning) {
      state = state.copyWith(
        phase: SessionPhase.playing,
        state: snapshot,
        syncedAt: DateTime.now(),
      );
      // نضرب تاني بالظبط لما نافذة السؤال تخلص (أو العدّاد يخلص).
      _scheduleWindow(
        snapshot.isCountingDown
            ? snapshot.countdownSeconds
            : snapshot.secondsLeftInQuestion,
      );
      return;
    }

    final lobby = await data.lobby(token: token, code: state.code);
    state = state.copyWith(
      phase: SessionPhase.lobby,
      players: lobby?.players ?? const [],
      isHost: lobby?.isHost ?? state.isHost,
    );
  }

  /// إنهاء السيشن يدويًا (صاحب السيشن).
  Future<void> finish() async {
    final token = _token;
    if (token == null || state.code.isEmpty) return;
    final standings = await _ref
        .read(sessionDataSourceProvider)
        .finish(token: token, code: state.code);
    _stopPolling();
    state = state.copyWith(phase: SessionPhase.result, standings: standings);
  }

  /// ريماتش: سيشن جديدة بنفس الأسئلة.
  Future<void> rematch() async {
    final token = _token;
    if (token == null) return;
    // الريماتش بيبني سيشن جديدة على نفس أسئلة السيشن اللي فاتت
    // (بالبطاقة source)، عشان يبقى نفس الامتحان مش امتحان تاني.
    final info = await _ref.read(sessionDataSourceProvider).create(
          token: token,
          questionCount: state.questionCount,
          sourceSession: state.sessionId.isEmpty ? null : state.sessionId,
        );
    if (info == null) return;
    state = SessionUiState(
      phase: SessionPhase.lobby,
      code: info.code,
      sessionId: info.sessionId,
      isHost: true,
      questionCount: info.questionCount,
      durationSeconds: info.durationSeconds,
    );
    _startPolling();
  }

  void leave() {
    _stopPolling();
    state = const SessionUiState();
  }

  void _startPolling() {
    _poll?.cancel();
    // شبكة أمان كل ٥ ثواني: الوقت الحقيقي من السيرفر، والضربة الدقيقة
    // بتيجي من _scheduleWindow.
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => refresh());
  }

  void _scheduleWindow(int seconds) {
    _window?.cancel();
    if (seconds <= 0) return;
    // +٣٠٠ مللي: عشان السيرفر يكون عدّى لحظة التغيير فعلًا.
    _window = Timer(Duration(seconds: seconds, milliseconds: 300), refresh);
  }

  void _stopPolling() {
    _poll?.cancel();
    _poll = null;
    _window?.cancel();
    _window = null;
  }

  @override
  void dispose() {
    _stopPolling();
    _window?.cancel();
    super.dispose();
  }
}

final sessionControllerProvider =
    StateNotifierProvider<SessionController, SessionUiState>((ref) {
  return SessionController(ref);
});
