import 'package:exam_night/features/play/presentation/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the confetti plays once and then stops', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ConfettiBurst())),
    );
    await tester.pump(const Duration(milliseconds: 600));
    // لو الأنيميشن فضل شغال على طول، السطر ده هو اللي هيعلّق.
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
