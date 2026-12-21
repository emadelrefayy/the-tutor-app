import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/features/characters/presentation/characters_controller.dart';
import 'package:exam_night/features/characters/presentation/characters_screen.dart';
import 'package:exam_night/features/characters/presentation/student_avatar.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/content/presentation/content_pack_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// صور الأرت الجديد: معرض الشخصيات، وسطر «الاسم + وش الشخصية».
///
/// الاختبار ده مستقل عن مسار اللعب، عشان صورة الشاشة متعتمدش على تنقّل.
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

void main() {
  late ContentPack pack;

  setUpAll(() async {
    pack = ContentPack.fromJson(
      jsonDecode(File('assets/content/content_pack.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    const families = {
      'ReadexPro': 'assets/fonts/ReadexPro-Regular.ttf',
      'Cairo': 'assets/fonts/Cairo-Regular.ttf',
      'Tajawal': 'assets/fonts/Tajawal-Regular.ttf',
      'Roboto': 'assets/fonts/ReadexPro-Regular.ttf',
      'MaterialIcons':
          '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    };
    for (final entry in families.entries) {
      final file = File(entry.value);
      if (!file.existsSync()) continue;
      final loader = FontLoader(entry.key)
        ..addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)));
      await loader.load();
    }
  });

  testWidgets('art: gallery and the student row', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        contentPackProvider.overrideWith((ref) async => pack),
        charactersProvider.overrideWith((ref) async => pack.characters),
      ],
      child: RepaintBoundary(
        key: const ValueKey('shot-root'),
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: const CharactersScreen(),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // صور الشخصيات في اختبار الويدجت مش بتتحمّل لوحدها.
    await tester.runAsync(() async {
      for (final c in pack.characters) {
        await precacheImage(AssetImage(c.avatarPath), tester.element(find.byType(CharactersScreen)));
        for (final mood in ['idle', 'happy', 'sad', 'thinking', 'celebrating']) {
          await precacheImage(
            AssetImage('assets/characters/${c.id}/$mood.png'),
            tester.element(find.byType(CharactersScreen)),
          );
        }
      }
    });
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/art_01_characters.png');

    // ومزاج تاني: كل مزاج لازم يعرض وضعه هو (مش نفس الصورة).
    final sad = find.text('زعلان');
    expect(sad, findsWidgets, reason: 'مُبدّل المزاج مش موجود');
    await tester.tap(sad.first);
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/art_02_characters_sad.png');

    // وتالت: «بيحتفل».
    final party = find.text('بيحتفل');
    if (party.evaluate().isNotEmpty) {
      await tester.tap(party.first);
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pumpAndSettle();
      await _shoot(tester, '/downloads/art_03_characters_party.png');
    }
  });
}
