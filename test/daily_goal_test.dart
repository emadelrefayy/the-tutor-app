import 'package:exam_night/core/l10n/strings.dart';
import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/features/goal/domain/daily_goal.dart';
import 'package:exam_night/features/goal/presentation/daily_goal_card.dart';
import 'package:exam_night/features/goal/presentation/daily_goal_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('هدف النهاردة', () {
    test('reads the server figure, and the bar follows it', () {
      // الهدف بقى بالأسئلة: ١٥ سؤال في اليوم.
      final goal = DailyGoal.fromJson(const {
        'day': '2026-12-21',
        'points': 30,
        'answered': 4,
        'correct': 3,
        'goal': 15,
        'done': false,
      });

      expect(goal.points, 30);
      expect(goal.answered, 4);
      expect(goal.goal, 15);
      expect(goal.done, isFalse);
      expect(goal.remaining, 11);
      expect(goal.progress, closeTo(4 / 15, 0.0001));
    });

    test('a day past the target is done, and the bar does not overflow', () {
      final goal = DailyGoal.fromJson(const {
        'points': 260,
        'answered': 20,
        'goal': 15,
        'done': true,
      });

      expect(goal.done, isTrue);
      expect(goal.remaining, 0);
      expect(goal.progress, 1.0);
    });

    test('a target of zero never divides', () {
      final goal = DailyGoal.fromJson(const {'points': 5, 'answered': 1, 'goal': 0});
      expect(goal.progress, 0);
    });
  });

  Widget wrap(DailyGoal? goal) => ProviderScope(
        overrides: [dailyGoalProvider.overrideWith((ref) async => goal)],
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
          home: const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: DailyGoalCard(),
            ),
          ),
        ),
      );

  testWidgets('the card says how much is left today', (tester) async {
    await tester.pumpWidget(wrap(DailyGoal.fromJson(const {
      'points': 30,
      'answered': 4,
      'goal': 15,
      'done': false,
    })));
    await tester.pumpAndSettle();

    expect(find.text(Strings.goalTitle), findsOneWidget);
    expect(find.textContaining('4 ${Strings.goalOf} 15'), findsOneWidget);
    expect(find.textContaining('11 ${Strings.goalUnit}'), findsOneWidget);
    expect(find.textContaining(Strings.goalDone), findsNothing);
  });

  testWidgets('a finished day says so', (tester) async {
    await tester.pumpWidget(wrap(DailyGoal.fromJson(const {
      'points': 150,
      'answered': 15,
      'goal': 15,
      'done': true,
    })));
    await tester.pumpAndSettle();

    expect(find.textContaining(Strings.goalDone), findsOneWidget);
  });

  testWidgets('no figure yet means no card, never a zero', (tester) async {
    await tester.pumpWidget(wrap(null));
    await tester.pumpAndSettle();

    expect(find.text(Strings.goalTitle), findsNothing);
  });
}
