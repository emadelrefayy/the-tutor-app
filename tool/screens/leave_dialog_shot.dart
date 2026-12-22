// حوار «تخرج من السيشن؟» في الوضع الغامق — من الـroute الحقيقية.
// flutter test tool/screens/leave_dialog_shot.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/features/session/domain/session_models.dart';
import 'package:exam_night/features/session/presentation/session_controller.dart';
import 'package:exam_night/features/session/presentation/session_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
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

  testWidgets('حوار الخروج — غامق', (tester) async {
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionControllerProvider.overrideWith((ref) => _PlayingController(ref)),
      ],
      child: MaterialApp(
        theme: AppTheme.dark(),
        builder: (context, child) => RepaintBoundary(
          key: const ValueKey('shot-root'),
          child: child,
        ),
        home: const SessionScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    final boundary = tester.firstRenderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('shot-root')));
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/dialog_leave_dark.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
  });
}
