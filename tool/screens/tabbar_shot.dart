// قبل/بعد لشريط التابات: مكان تاب «مدرسين اللعبة» بقى «سيشن».
//
//   flutter test tool/screens/tabbar_shot.dart

import 'dart:io';
import 'dart:ui' as ui;

import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/core/ui/badge_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _meTint = Color(0xFFE4644B);
const _sessionTint = Color(0xFF17A398);
const _teachersTint = Color(0xFF17A398);
const _boardTint = Color(0xFFE9A227);
const _playTint = Color(0xFF2E7DF6);

Widget _bar({required bool session, required int selected}) {
  return NavigationBar(
    selectedIndex: selected,
    onDestinationSelected: (_) {},
    destinations: [
      NavigationDestination(
        icon: const BadgeIcon(glyph: BadgeGlyph.play, size: 26, tint: _playTint),
        selectedIcon:
            const BadgeIcon(glyph: BadgeGlyph.play, size: 30, tint: _playTint),
        label: 'العب',
      ),
      NavigationDestination(
        icon: const BadgeIcon(
            glyph: BadgeGlyph.leaderboard, size: 26, tint: _boardTint),
        selectedIcon: const BadgeIcon(
            glyph: BadgeGlyph.leaderboard, size: 30, tint: _boardTint),
        label: 'الترتيب',
      ),
      if (session)
        const NavigationDestination(
          icon: BadgeIcon(
              glyph: BadgeGlyph.session, size: 26, tint: _sessionTint),
          selectedIcon:
              BadgeIcon(glyph: BadgeGlyph.session, size: 30, tint: _sessionTint),
          label: 'سيشن',
        )
      else
        const NavigationDestination(
          icon: BadgeIcon(
              glyph: BadgeGlyph.teachers, size: 26, tint: _teachersTint),
          selectedIcon: BadgeIcon(
              glyph: BadgeGlyph.teachers, size: 30, tint: _teachersTint),
          label: 'مدرسين اللعبة',
        ),
      NavigationDestination(
        icon: const BadgeIcon(glyph: BadgeGlyph.me, size: 26, tint: _meTint),
        selectedIcon:
            const BadgeIcon(glyph: BadgeGlyph.me, size: 30, tint: _meTint),
        label: 'أنت',
      ),
    ],
  );
}

Widget _section(String title, Widget bar, ThemeData theme) {
  return Theme(
    data: theme,
    child: Container(
      color: theme.scaffoldBackgroundColor,
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title,
              textAlign: TextAlign.right,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface)),
          const SizedBox(height: 4),
          bar,
        ],
      ),
    ),
  );
}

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
  });

  testWidgets('tab bar before/after', (tester) async {
    tester.view.physicalSize = const Size(900, 1250);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final light = AppTheme.light();
    final dark = AppTheme.dark();

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: light,
        home: RepaintBoundary(
          key: const ValueKey('shot-root'),
          child: Scaffold(
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _section('قبل — فاتح', _bar(session: false, selected: 0), light),
                _section('بعد — فاتح', _bar(session: true, selected: 2), light),
                _section('قبل — غامق', _bar(session: false, selected: 0), dark),
                _section('بعد — غامق', _bar(session: true, selected: 2), dark),
                // الأيقونة لوحدها على ٤٨ بكسل، فاتح وغامق.
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: const [
                      BadgeIcon(
                          glyph: BadgeGlyph.session, size: 48, tint: _sessionTint),
                      Text('٤٨ بكسل'),
                    ],
                  ),
                ),
                Container(
                  color: const Color(0xFF1B2026),
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: const [
                      BadgeIcon(
                          glyph: BadgeGlyph.session, size: 48, tint: _sessionTint),
                      Text('٤٨ بكسل',
                          style: TextStyle(color: Color(0xFFE8EBEF))),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _shoot(tester, '/downloads/tabbar_before_after.png');
  });
}
