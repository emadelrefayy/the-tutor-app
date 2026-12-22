import 'package:exam_night/core/l10n/strings.dart';
import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/features/auth/domain/student_session.dart';
import 'package:exam_night/features/auth/presentation/auth_controller.dart';
import 'package:exam_night/features/leaderboard/domain/leaderboard.dart';
import 'package:exam_night/features/leaderboard/presentation/leaderboard_controller.dart';
import 'package:exam_night/features/leaderboard/presentation/leaderboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('رصيد الترتيب بيتكتب جنبه الوحدة «جنيه»',
      (tester) async {
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final board = Leaderboard(
      grades: [
        for (final grade in Leaderboard.allGrades)
          GradeBoard(
            grade: grade,
            entries: grade == 4
                ? const [
                    LeaderboardEntry(
                      studentId: 's1',
                      displayName: 'روما',
                      grade: 4,
                      points: 480,
                      rank: 1,
                    ),
                  ]
                : const [],
          ),
      ],
      overall: const [
        LeaderboardEntry(
          studentId: 's1',
          displayName: 'روما',
          grade: 4,
          points: 480,
          rank: 1,
        ),
      ],
      asOf: DateTime.utc(2026, 12, 22),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentSessionProvider.overrideWithValue(
            StudentSession(
              token: 't',
              studentId: 's1',
              displayName: 'روما',
              grade: 4,
              signedInAt: DateTime.utc(2026, 12, 22),
            ),
          ),
          leaderboardProvider.overrideWith((ref) async => board),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, inner) =>
              Directionality(textDirection: TextDirection.rtl, child: inner!),
          home: const LeaderboardScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // الرصيد مش رقم لوحده: الوحدة جنبه زي باقي الشاشات.
    expect(find.text('480 ${Strings.boardUnit}'), findsOneWidget);
    expect(find.text(Strings.boardUnit), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
