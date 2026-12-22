// الرجوع ما بيعملش reload: الحالة اللي كانت على الشاشة تفضل زي ما هي.
import 'package:exam_night/features/leaderboard/presentation/leaderboard_screen.dart';
import 'package:exam_night/features/settings/presentation/about_screen.dart';
import 'package:exam_night/features/settings/presentation/settings_screen.dart';
import 'package:exam_night/core/di/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  testWidgets('فلتر الصف في الترتيب بيفضل زي ما هو بعد الرجوع', (tester) async {
    final nav = await pumpTestApp(
      tester,
      home: const LeaderboardScreen(),
      extra: [leaderboardRepositoryProvider.overrideWithValue(FakeLeaderboard())],
    );

    final chips = find.byType(ChoiceChip);
    expect(chips, findsWidgets, reason: 'مفيش شرائح صفوف في الترتيب');

    // نختار صف مختلف عن المختار حاليًا.
    ChoiceChip selectedNow() =>
        tester.widgetList<ChoiceChip>(chips).firstWhere((c) => c.selected);
    final before = selectedNow().label;
    final other = tester
        .widgetList<ChoiceChip>(chips)
        .firstWhere((c) => !c.selected, orElse: () => selectedNow());
    await tester.tap(find.byWidget(other));
    await tester.pumpAndSettle();
    final picked = selectedNow().label;
    expect(picked, isNot(before), reason: 'الفلتر ما اتغيّرش أصلاً');

    // شاشة فوقها، وبعدين رجوع.
    nav.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
    );
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(selectedNow().label, picked,
        reason: 'الرجوع عمل reload وضيّع فلتر الصف');
  });

  testWidgets('مفتاح في الإعدادات بيفضل زي ما هو بعد الرجوع', (tester) async {
    final nav = await pumpTestApp(tester, home: const SettingsScreen());

    final switches = find.byType(Switch);
    expect(switches, findsWidgets);
    final before = tester.widget<Switch>(switches.first).value;

    await tester.tap(switches.first);
    await tester.pumpAndSettle();
    final after = tester.widget<Switch>(switches.first).value;
    expect(after, isNot(before), reason: 'المفتاح ما اتغيّرش أصلاً');

    nav.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
    );
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(switches.first).value, after,
        reason: 'الرجوع عمل reload وضيّع الحالة');
  });
}
