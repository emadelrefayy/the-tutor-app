// صور شاشات السيشن الجماعي: غرفة الانتظار، السؤال، النتيجة.
// flutter test tool/screens/session_shot.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/features/session/domain/session_models.dart';
import 'package:exam_night/features/session/presentation/session_controller.dart';
import 'package:exam_night/features/session/presentation/session_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _shoot(WidgetTester tester, String path) async {
  final boundary = tester.firstRenderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('shot-root')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Future<void> _pump(WidgetTester tester, ThemeData theme, Widget home, String out) async {
  tester.view.physicalSize = const Size(1170, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: theme,
    debugShowCheckedModeBanner: false,
    locale: const Locale('ar'),
    home: RepaintBoundary(key: const ValueKey('shot-root'), child: home),
  ));
  await tester.pump(const Duration(milliseconds: 300));
  await _shoot(tester, out);
}

void main() {
  setUpAll(() async {
    for (final entry in {
      'ReadexPro': 'assets/fonts/ReadexPro-Regular.ttf',
      'Cairo': 'assets/fonts/Cairo-Regular.ttf',
      'Tajawal': 'assets/fonts/Tajawal-Regular.ttf',
      'Roboto': 'assets/fonts/ReadexPro-Regular.ttf',
      'MaterialIcons': '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    }.entries) {
      final file = File(entry.value);
      if (!file.existsSync()) continue;
      final loader = FontLoader(entry.key)
        ..addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)));
      await loader.load();
    }
  });

  final lobby = SessionUiState(
    phase: SessionPhase.lobby,
    code: 'DEHAGB',
    isHost: true,
    questionCount: 10,
    durationSeconds: 180,
    players: const [
      SessionPlayer(name: 'إيماد'),
      SessionPlayer(name: 'يوسف'),
      SessionPlayer(name: 'مريم'),
    ],
  );

  final play = SessionUiState(
    phase: SessionPhase.playing,
    code: 'DEHAGB',
    questionCount: 10,
    state: const SessionState(
      status: 'running',
      secondsLeft: 118,
      currentPosition: 1,
      perQuestionSeconds: 18,
      secondsLeftInQuestion: 14,
      questionCount: 10,
      myScore: 20,
      myCorrect: 2,
      isHost: false,
      answers: [],
      questions: [
        SessionQuestion(
          position: 1,
          id: 'q1',
          prompt: 'ما ناتج ١٢ − ٥ ؟',
          options: ['٥', '٧', '١٢', '١٧'],
          kind: 'choice',
        ),
      ],
    ),
  );

  final result = SessionUiState(
    phase: SessionPhase.result,
    code: 'DEHAGB',
    questionCount: 10,
    standings: const [
      SessionStanding(rank: 1, name: 'مريم', score: 90, correct: 9, answered: 10),
      SessionStanding(rank: 2, name: 'إيماد', score: 70, correct: 7, answered: 10),
      SessionStanding(rank: 3, name: 'يوسف', score: 50, correct: 5, answered: 9),
    ],
  );

  final divide = SessionUiState(
    phase: SessionPhase.playing,
    code: 'DEHAGB',
    questionCount: 10,
    state: const SessionState(
      status: 'running',
      secondsLeft: 96,
      currentPosition: 2,
      perQuestionSeconds: 18,
      secondsLeftInQuestion: 14,
      questionCount: 10,
      myScore: 30,
      myCorrect: 3,
      isHost: false,
      answers: [],
      questions: [
        SessionQuestion(
          position: 2,
          id: 'q2',
          prompt: '٢٠ ÷ ٤ = ؟',
          options: ['٤', '٥', '٦', '٢٠'],
          kind: 'choice',
        ),
      ],
    ),
  );

  final longExpr = SessionUiState(
    phase: SessionPhase.playing,
    code: 'DEHAGB',
    questionCount: 10,
    state: const SessionState(
      status: 'running',
      secondsLeft: 84,
      currentPosition: 3,
      perQuestionSeconds: 18,
      secondsLeftInQuestion: 14,
      questionCount: 10,
      myScore: 40,
      myCorrect: 4,
      isHost: false,
      answers: [],
      questions: [
        SessionQuestion(
          position: 3,
          id: 'q3',
          prompt: 'أوجد قيمة التعبير: ٣٠ × ٢٫٥ + ٤٧٫١٨ − ٣٫١٢ ÷ ٠٫١ = ______',
          options: ['٧٥', '٨٠', '٨٥', '٩٠'],
          kind: 'choice',
        ),
      ],
    ),
  );

  final countdown = SessionUiState(
    phase: SessionPhase.playing,
    code: 'DEHAGB',
    questionCount: 10,
    state: const SessionState(
      status: 'running',
      secondsLeft: 183,
      myScore: 0,
      myCorrect: 0,
      isHost: false,
      answers: [],
      countdownSeconds: 3,
      perQuestionSeconds: 18,
      questionCount: 10,
      questions: [
        SessionQuestion(
          position: 1,
          id: 'q1',
          prompt: 'ما ناتج ١٢ − ٥ ؟',
          options: ['٥', '٧', '١٢', '١٧'],
          kind: 'choice',
        ),
      ],
    ),
  );

  final answered = SessionUiState(
    phase: SessionPhase.playing,
    code: 'DEHAGB',
    questionCount: 10,
    state: const SessionState(
      status: 'running',
      secondsLeft: 110,
      myScore: 15,
      myCorrect: 1,
      isHost: false,
      currentPosition: 1,
      perQuestionSeconds: 18,
      secondsLeftInQuestion: 11,
      questionCount: 10,
      answers: [
        SessionAnswer(position: 1, chosen: 1, correct: true, points: 15),
      ],
      questions: [
        SessionQuestion(
          position: 1,
          id: 'q1',
          prompt: 'ما ناتج ١٢ − ٥ ؟',
          options: ['٥', '٧', '١٢', '١٧'],
          kind: 'choice',
        ),
      ],
    ),
  );

  final mixed = SessionUiState(
    phase: SessionPhase.playing,
    code: 'DEHAGB',
    questionCount: 10,
    state: const SessionState(
      status: 'running',
      secondsLeft: 72,
      currentPosition: 4,
      perQuestionSeconds: 18,
      secondsLeftInQuestion: 14,
      questionCount: 10,
      myScore: 50,
      myCorrect: 5,
      isHost: false,
      answers: [],
      questions: [
        SessionQuestion(
          position: 4,
          id: 'q4',
          prompt: 'هل التحويل صحيح؟ ٧٨٢ مم = ______ سم باستخدام ٧٨٢ × ١٠',
          options: ['نعم', 'لا'],
          kind: 'choice',
        ),
      ],
    ),
  );

  for (final entry in {'light': AppTheme.light(), 'dark': AppTheme.dark()}.entries) {
    final mode = entry.key;
    testWidgets('lobby $mode', (tester) async {
      await _pump(tester, entry.value,
          SessionLobbyView(ui: lobby, onStart: () {}, onLeave: () {}),
          '/downloads/session_lobby_$mode.png');
    });
    testWidgets('play $mode', (tester) async {
      await _pump(tester, entry.value,
          SessionPlayView(ui: play, onAnswer: (p, c) async {}),
          '/downloads/session_play_$mode.png');
    });
    testWidgets('divide $mode', (tester) async {
      await _pump(tester, entry.value,
          SessionPlayView(ui: divide, onAnswer: (p, c) async {}),
          '/downloads/session_divide_$mode.png');
    });
    testWidgets('long $mode', (tester) async {
      await _pump(tester, entry.value,
          SessionPlayView(ui: longExpr, onAnswer: (p, c) async {}),
          '/downloads/session_long_$mode.png');
    });
    testWidgets('mixed $mode', (tester) async {
      await _pump(tester, entry.value,
          SessionPlayView(ui: mixed, onAnswer: (p, c) async {}),
          '/downloads/session_mixed_$mode.png');
    });
    testWidgets('lobby copied $mode', (tester) async {
      // الحافظة مش موجودة في الاختبار، فبنرد على النداء بنفسنا.
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => null,
      );
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      tester.view.physicalSize = const Size(1170, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: entry.value,
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: RepaintBoundary(
            key: const ValueKey('shot-root'),
            child: SessionLobbyView(ui: lobby, onStart: () {}, onLeave: () {})),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('انسخ'));
      await tester.pump(const Duration(milliseconds: 100));
      await _shoot(tester, '/downloads/session_lobby_copied_$mode.png');
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpWidget(const SizedBox());
    });
    testWidgets('countdown $mode', (tester) async {
      await _pump(tester, entry.value,
          SessionPlayView(ui: countdown, onAnswer: (p, c) async {}),
          '/downloads/session_countdown_$mode.png');
    });
    testWidgets('answered $mode', (tester) async {
      await _pump(tester, entry.value,
          SessionPlayView(ui: answered, onAnswer: (p, c) async {}),
          '/downloads/session_answered_$mode.png');
    });
    testWidgets('result $mode', (tester) async {
      await _pump(tester, entry.value,
          SessionResultView(ui: result, onRematch: () {}, onLeave: () {}),
          '/downloads/session_result_$mode.png');
    });
  }
}
