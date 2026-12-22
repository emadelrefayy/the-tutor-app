import 'dart:convert';
import 'dart:io';

import 'package:exam_night/features/session/domain/session_models.dart';
import 'package:exam_night/features/session/presentation/session_controller.dart';
import 'package:exam_night/features/session/presentation/session_screens.dart';
import 'package:flutter/material.dart';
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

    final first = state.questions.first;
    // السؤال بقى بيتقسم: العربي في TextSpan والتعبير في WidgetSpan بـLTR.
    expect(find.textContaining('سؤال'), findsWidgets);
    expect(find.text('3-1'), findsOneWidget);
    expect(find.text('${state.secondsLeft} ث'), findsOneWidget);

    await tester.tap(find.text(first.options.first));
    await tester.pump();

    expect(sentPosition, first.position);
    expect(sentChosen, 0);

    // نقفل المؤقت المحلي عشان الاختبار ما يسبش timers شغالة.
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
