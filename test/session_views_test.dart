import 'dart:convert';
import 'dart:io';

import 'package:exam_night/features/session/domain/session_models.dart';
import 'package:exam_night/features/session/presentation/session_controller.dart';
import 'package:exam_night/features/session/presentation/session_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// الشاشات بتتجرّب هنا على نفس الردود الحقيقية اللي جاية من Postgres محلي،
/// فلو الشكل اتغيّر في السيرفر أو الشاشة مبقتش تعرضه، الاختبار هيقع.
void main() {
  late Map<String, dynamic> p;

  setUpAll(() {
    p = Map<String, dynamic>.from(
      jsonDecode(File('test/fixtures/session_payloads.json').readAsStringSync()) as Map,
    );
  });

  Widget wrap(Widget child) => MaterialApp(home: child);

  testWidgets('غرفة الانتظار بتعرض الكود واللاعبين وزرار البدء', (tester) async {
    final lobby = SessionLobby.fromJson(Map<String, dynamic>.from(p['lobby'] as Map));
    var started = false;
    await tester.pumpWidget(wrap(SessionLobbyView(
      ui: SessionUiState(
        phase: SessionPhase.lobby,
        code: lobby.code,
        isHost: lobby.isHost,
        players: lobby.players,
        questionCount: lobby.questionCount,
        durationSeconds: lobby.durationSeconds,
      ),
      onStart: () => started = true,
      onLeave: () {},
    )));

    expect(find.text(lobby.code), findsOneWidget);
    expect(find.text('سليم'), findsOneWidget);
    expect(find.text('مريم'), findsOneWidget);

    await tester.tap(find.text('ابدأ'));
    expect(started, isTrue);
  });

  testWidgets('زرار النسخ بياخد الكود ويقول اتنسخ', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    await tester.pumpWidget(wrap(SessionLobbyView(
      ui: const SessionUiState(
          phase: SessionPhase.lobby, code: 'DEHAGB', isHost: true),
      onStart: () {},
      onLeave: () {},
    )));

    expect(find.text('انسخ'), findsOneWidget);
    await tester.tap(find.text('انسخ'));
    await tester.pump();

    // الكود اللي اتحط في الحافظة هو كود السيشن بالظبط.
    expect(copied, 'DEHAGB');
    // والتأكيد ظهر مكان الزرار.
    expect(find.text('اتنسخ'), findsOneWidget);
    expect(find.text('انسخ'), findsNothing);

    // بعد ثانيتين بيرجع لشكله الأصلي.
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('انسخ'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('اللاعب مش صاحب السيشن مش بيشوف زرار البدء', (tester) async {
    await tester.pumpWidget(wrap(SessionLobbyView(
      ui: const SessionUiState(phase: SessionPhase.lobby, code: 'ABC123', isHost: false),
      onStart: () {},
      onLeave: () {},
    )));
    expect(find.text('ابدأ'), findsNothing);
    expect(find.text('مستنيين صاحب السيشن يبدأ'), findsOneWidget);
  });

  testWidgets('شاشة اللعب بتعرض السؤال والتايمر وتبعت الإجابة', (tester) async {
    final state = SessionState.fromJson(Map<String, dynamic>.from(p['state_running'] as Map));
    int? sentPosition;
    int? sentChosen;

    await tester.pumpWidget(wrap(SessionPlayView(
      ui: SessionUiState(phase: SessionPhase.playing, state: state),
      onAnswer: (position, chosen) async {
        sentPosition = position;
        sentChosen = chosen;
      },
    )));

    // السؤال اللي بيتعرض هو السؤال الحالي من السيرفر (مش أول سؤال في القايمة).
    final first = state.currentQuestion!;
    expect(find.text('سؤال ${first.position} من ${state.questions.length}'),
        findsOneWidget);
    // التايمر المعروض بقى نافذة السؤال، مش تايمر السيشن كله.
    expect(find.text('${state.secondsLeftInQuestion} ث'), findsOneWidget);

    // أول زرار في الشاشة = أول اختيار في السؤال الحالي.
    await tester.tap(find.byType(OutlinedButton).first);
    await tester.pump();

    expect(sentPosition, first.position);
    expect(sentChosen, 0);

    // نقفل المؤقت المحلي عشان الاختبار ما يسبش timers شغالة.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('عدّاد البداية بيظهر للكل بنفس الرقم', (tester) async {
    final state = SessionState.fromJson(
      Map<String, dynamic>.from(p['state_countdown'] as Map),
    );
    expect(state.isCountingDown, isTrue);

    await tester.pumpWidget(wrap(SessionPlayView(
      ui: SessionUiState(
        phase: SessionPhase.playing,
        state: state,
        syncedAt: DateTime.now(),
      ),
      onAnswer: (_, __) async {},
    )));

    expect(find.text('استعد'), findsOneWidget);
    expect(find.text('${state.countdownSeconds}'), findsOneWidget);
    expect(find.text('الأسئلة هتبدأ عند الكل في نفس اللحظة'), findsOneWidget);
    // مفيش سؤال معروض قبل ما العدّاد يخلص.
    expect(find.text('3-1'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('السؤال اللي بيتعرض هو رقم السؤال اللي السيرفر قال عليه', (tester) async {
    final state = SessionState.fromJson(
      Map<String, dynamic>.from(p['state_next_question'] as Map),
    );
    expect(state.currentPosition, 2);

    await tester.pumpWidget(wrap(SessionPlayView(
      ui: SessionUiState(
        phase: SessionPhase.playing,
        state: state,
        syncedAt: DateTime.now(),
      ),
      onAnswer: (_, __) async {},
    )));

    // التاني هو اللي معروض، مش الأول.
    final second = state.questions.firstWhere((q) => q.position == 2);
    expect(second.position, 2);
    expect(find.text('سؤال 2 من ${state.questions.length}'), findsOneWidget);
    expect(find.text('سؤال 1 من ${state.questions.length}'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('شاشة الترتيب بتعرض المراكز والريماتش', (tester) async {
    final finish = Map<String, dynamic>.from(p['finish'] as Map);
    final standings = (finish['standings'] as List)
        .map((r) => SessionStanding.fromJson(Map<String, dynamic>.from(r as Map)))
        .toList();
    var rematch = false;
    final wallet = SessionWallet.fromJson(
      Map<String, dynamic>.from(p['points'] as Map),
    );

    await tester.pumpWidget(wrap(SessionResultView(
      ui: SessionUiState(
        phase: SessionPhase.result,
        standings: standings,
        wallet: wallet,
      ),
      onRematch: () => rematch = true,
      onLeave: () {},
    )));

    expect(find.text('مريم'), findsOneWidget);
    // اسم المحفظة اللي إيماد اختاره بالحرف.
    expect(find.text('رصيد الجوالات'), findsOneWidget);
    expect(
      find.textContaining('${wallet.points} جنيه · ${wallet.wins} فوز'),
      findsOneWidget,
    );
    expect(
      find.text('${standings.first.score} جنيه · صح ${standings.first.correct} · '
          'غلط ${standings.first.wrong}'),
      findsOneWidget,
    );
    // اسم المحفظة اللي إيماد اختاره بالحرف.
    expect(find.text('رصيد الجوالات'), findsOneWidget);
    expect(
      find.textContaining('${wallet.points} جنيه · ${wallet.wins} فوز'),
      findsOneWidget,
    );

    await tester.tap(find.text('ريماتش'));
    expect(rematch, isTrue);
  });
}
