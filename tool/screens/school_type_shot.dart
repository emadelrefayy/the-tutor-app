// Renders the school-type screens to PNG files at phone size, with the app's
// own font and theme, so they can be looked at before anyone installs a build.
//
//   flutter test tool/screens/school_type_shot.dart
//
// It writes to /downloads/. Not part of the suite in test/.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/features/school/data/school_type_store.dart';
import 'package:exam_night/features/school/domain/school_type.dart';
import 'package:exam_night/features/school/presentation/school_type_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _shoot(WidgetTester tester, String path) async {
  final boundary = tester.firstRenderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Widget _wrap(Widget child, KeyValueStore kv) {
  final base = AppTheme.light();
  return ProviderScope(
    overrides: [keyValueStoreProvider.overrideWithValue(kv)],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: base,
      locale: const Locale('ar'),
      builder: (context, inner) =>
          Directionality(textDirection: TextDirection.rtl, child: inner!),
      home: RepaintBoundary(child: child),
    ),
  );
}

void main() {
  setUpAll(() async {
    // The app's own Arabic face, loaded under every family name the theme can
    // fall back to, plus the icon font: without them a test paints boxes.
    const families = {
      'Tajawal': 'assets/fonts/Tajawal-Regular.ttf',
      'Roboto': 'assets/fonts/Tajawal-Regular.ttf',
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

  testWidgets('first run, nothing chosen yet', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(const SchoolTypeScreen(), kv));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _shoot(tester, '/downloads/shot_school_type_first.png');
  });

  testWidgets('opened from settings, with a choice already made',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.open();
    await SchoolTypeStore(kv).write(SchoolType.government);
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(const SchoolTypeScreen(canGoBack: true), kv),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _shoot(tester, '/downloads/shot_school_type_settings.png');
  });
}
