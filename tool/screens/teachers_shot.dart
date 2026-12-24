// صور «مدرسين اللعبة»: كارت الرئيسية وشاشة الكروت، في الوضعين.
//
//   flutter test tool/screens/teachers_shot.dart
//
// بتكتب PNG في /downloads. مش جزء من الـsuite في test/.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/features/characters/presentation/characters_controller.dart';
import 'package:exam_night/features/characters/presentation/characters_screen.dart';
import 'package:exam_night/features/characters/presentation/characters_strip_card.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/content/presentation/content_pack_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

Future<void> _pump(
  WidgetTester tester,
  ContentPack pack,
  Widget child,
  ThemeData theme,
) async {
  SharedPreferences.setMockInitialValues({});
  final kv = await KeyValueStore.open();
  tester.view.physicalSize = const Size(1080, 1920);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        contentPackProvider.overrideWith((ref) async => pack),
        schoolPackProvider.overrideWith((ref) async => pack),
        charactersProvider.overrideWith((ref) async => pack.characters),
      ],
      child: MaterialApp(
        theme: theme,
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          key: const ValueKey('shot-root'),
          child: Scaffold(
            body: SafeArea(child: child),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  // الصور بتتحمّل من الأصول بشكل غير متزامن، فلازم نفسح لها وقت قبل التصوير.
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
  await tester.pumpAndSettle();
}

void main() {
  late ContentPack pack;

  setUpAll(() async {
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
    pack = ContentPack.fromJson(
      jsonDecode(File('assets/content/content_pack.json').readAsStringSync())
          as Map<String, dynamic>,
    );
  });

  testWidgets('card light', (tester) async {
    await _pump(
      tester,
      pack,
      const Padding(
        padding: EdgeInsets.all(16),
        child: Align(
          alignment: Alignment.topCenter,
          child: CharactersStripCard(),
        ),
      ),
      AppTheme.light(),
    );
    await _shoot(tester, '/downloads/teachers_card_light.png');
  });

  testWidgets('asset check', (tester) async {
    final ok = await tester.runAsync(() async {
      try {
        await rootBundle.load('assets/characters/roma/idle.png');
        return 'ok';
      } catch (e) {
        return 'fail: $e';
      }
    });
    // ignore: avoid_print
    print('ASSET roma idle: $ok');
  });

  testWidgets('screen light', (tester) async {
    await _pump(tester, pack, const CharactersScreen(), AppTheme.light());
    await _shoot(tester, '/downloads/teachers_screen_light.png');
  });

  testWidgets('screen dark', (tester) async {
    await _pump(tester, pack, const CharactersScreen(), AppTheme.dark());
    await _shoot(tester, '/downloads/teachers_screen_dark.png');
  });
}
