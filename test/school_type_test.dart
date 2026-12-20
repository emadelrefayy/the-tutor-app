// The school type is asked once and remembered. These tests pin the two things
// that would quietly break it: the stored value surviving a restart, and the
// question appearing when nothing has been chosen.

import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/features/school/data/school_type_store.dart';
import 'package:exam_night/features/school/domain/school_type.dart';
import 'package:exam_night/features/school/presentation/school_type_controller.dart';
import 'package:exam_night/features/school/presentation/school_type_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('an unknown stored value reads as "not chosen", never a guess', () {
    expect(SchoolType.fromId(null), isNull);
    expect(SchoolType.fromId(''), isNull);
    expect(SchoolType.fromId('ministry'), isNull);
    expect(SchoolType.fromId('language'), SchoolType.language);
    expect(SchoolType.fromId('government'), SchoolType.government);
  });

  test('the store keeps the id, not the label', () async {
    final store = SchoolTypeStore(await KeyValueStore.open());
    expect(store.read(), isNull);

    await store.write(SchoolType.language);
    expect(store.read(), SchoolType.language);

    final reopened = SchoolTypeStore(await KeyValueStore.open());
    expect(reopened.read(), SchoolType.language);

    await reopened.clear();
    expect(reopened.read(), isNull);
  });

  test('choosing saves and forget removes', () async {
    final kv = await KeyValueStore.open();
    final container = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(kv)],
    );
    addTearDown(container.dispose);

    final controller = container.read(schoolTypeControllerProvider.notifier);
    expect(container.read(schoolTypeProvider), isNull);

    await controller.choose(SchoolType.government);
    expect(container.read(schoolTypeProvider), SchoolType.government);
    expect(SchoolTypeStore(kv).read(), SchoolType.government);

    await controller.forget();
    expect(container.read(schoolTypeProvider), isNull);
    expect(SchoolTypeStore(kv).read(), isNull);
  });

  testWidgets('the screen asks, and a tap answers', (tester) async {
    final kv = await KeyValueStore.open();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [keyValueStoreProvider.overrideWithValue(kv)],
        child: const MaterialApp(home: SchoolTypeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('اختار نوع مدرستك'), findsOneWidget);
    expect(find.text(SchoolType.government.label), findsOneWidget);
    expect(find.text(SchoolType.language.label), findsOneWidget);
    expect(find.text('الرياضيات والعلوم بالعربي'), findsOneWidget);
    expect(find.text('الرياضيات والعلوم بالإنجليزي'), findsOneWidget);

    await tester.tap(find.text(SchoolType.language.label));
    await tester.pumpAndSettle();

    expect(SchoolTypeStore(kv).read(), SchoolType.language);
    expect(find.text('اختار نوع مدرستك'), findsOneWidget);
  });

  testWidgets('opened from settings it can be closed', (tester) async {
    final kv = await KeyValueStore.open();
    await SchoolTypeStore(kv).write(SchoolType.government);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [keyValueStoreProvider.overrideWithValue(kv)],
        child: const MaterialApp(home: SchoolTypeScreen(canGoBack: true)),
      ),
    );
    await tester.pumpAndSettle();

    // Opened as a page (not the first screen), so it carries a title bar.
    expect(find.text('نوع المدرسة'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

    await tester.tap(find.text(SchoolType.language.label));
    await tester.pumpAndSettle();
    expect(SchoolTypeStore(kv).read(), SchoolType.language);
  });
}
