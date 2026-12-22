// الباك على كل شاشة: فيه سهم رجوع؟ وزر الأندرويد بيرجّع للجذر مش بيقفل التطبيق؟
import 'package:exam_night/features/characters/presentation/characters_screen.dart';
import 'package:exam_night/features/content/presentation/grade_screen.dart';
import 'package:exam_night/features/ladder/presentation/ladder_screen.dart';
import 'package:exam_night/features/leaderboard/presentation/leaderboard_screen.dart';
import 'package:exam_night/features/plan/presentation/study_plan_screen.dart';
import 'package:exam_night/features/report/presentation/report_screen.dart';
import 'package:exam_night/features/settings/presentation/about_screen.dart';
import 'package:exam_night/features/settings/presentation/reconnect_screen.dart';
import 'package:exam_night/features/settings/presentation/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

class _Root extends StatelessWidget {
  const _Root();
  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: Text('ROOT')));
}

void main() {
  final screens = <String, Widget Function()>{
    'الإعدادات': () => const SettingsScreen(),
    'عن اللعبة': () => const AboutScreen(),
    'إعادة الربط بالداتابيز': () => const ReconnectScreen(),
    'خطة المذاكرة': () => const StudyPlanScreen(),
    'مدرسين اللعبة': () => const CharactersScreen(),
    'الترتيب': () => const LeaderboardScreen(),
    'السلم': () => const LadderScreen(),
    'التقرير': () => const ReportScreen(),
    'السنة الدراسية': () => const GradeScreen(),
  };

  for (final entry in screens.entries) {
    testWidgets('${entry.key}: سهم رجوع + الباك بيرجّع للجذر', (tester) async {
      final nav = await pumpTestApp(tester, home: const _Root());

      nav.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => entry.value()),
      );
      await tester.pumpAndSettle();

      expect(find.byType(BackButton), findsWidgets,
          reason: '${entry.key}: مفيش سهم رجوع');

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('ROOT'), findsOneWidget,
          reason: '${entry.key}: الباك ما رجّعش للجذر');
    });
  }
}
