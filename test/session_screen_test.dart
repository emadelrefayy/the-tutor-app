import 'package:exam_night/features/session/presentation/session_controller.dart';
import 'package:exam_night/features/session/presentation/session_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('شاشة السيشن بتفتح على الإنشاء والانضمام', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // كنترولر حقيقي بدون أي نداء للسيرفر: الشاشة الأولى مش بتطلب حاجة.
          sessionControllerProvider.overrideWith((ref) => SessionController(ref)),
        ],
        child: const MaterialApp(home: SessionScreen()),
      ),
    );

    expect(find.text('السيشن'), findsOneWidget);
    expect(find.text('اعمل سيشن جديدة'), findsOneWidget);
    expect(find.text('اعمل السيشن'), findsOneWidget);
    expect(find.text('انضم'), findsOneWidget);
  });
}
