// الباك في نص اللعب لازم يسأل قبل ما يخرج — مش يخرج صامت.
import 'package:exam_night/features/session/domain/session_models.dart';
import 'package:exam_night/features/session/presentation/session_controller.dart';
import 'package:exam_night/features/session/presentation/session_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _PlayingController extends SessionController {
  _PlayingController(Ref ref) : super(ref) {
    state = const SessionUiState(
      phase: SessionPhase.playing,
      code: 'DEHAGB',
      questionCount: 10,
      state: SessionState(
        status: 'running',
        secondsLeft: 84,
        myScore: 40,
        myCorrect: 4,
        isHost: false,
        answers: [],
        questions: [
          SessionQuestion(
            position: 3,
            id: 'q3',
            prompt: 'ما ناتج ١٢ − ٥ ؟',
            options: ['٧', '٨', '٩', '١٠'],
            kind: 'choice',
          ),
        ],
      ),
    );
  }
}

void main() {
  testWidgets('زر الرجوع في اللعب بيفتح حوار تأكيد', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionControllerProvider.overrideWith((ref) => _PlayingController(ref)),
      ],
      child: const MaterialApp(home: SessionScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('تخرج من السيشن؟'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('تخرج من السيشن؟'), findsOneWidget);
    expect(find.text('كمّل'), findsOneWidget);
    expect(find.text('اخرج'), findsOneWidget);
  });
}
