// صور متحركة (فريمات) لحركة أيقونة المادة مع اللمس — بالأصول الحقيقية.
//
//   flutter test tool/screens/icon_press_shot.dart
//
// الفريمات بتتحفظ في /downloads/icon_press/fNN.png وبعدها بتتجمع GIF.
// بنقرأ صور المواد من assets/subjects (نفس اللي التطبيق بيستخدمها) بدل
// رموز Material المؤقتة، عشان الصور تبقى دليل حقيقي.

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/features/content/presentation/subject_icon_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _outDir = '/downloads/icon_press';
final _shotKey = GlobalKey();

/// المواد اللي بتظهر في الصور (٣ بس عشان الحركة تبان).
const _subjects = <(String, String)>[
  ('arabic', 'عربي'),
  ('islamic', 'دين'),
  ('math', 'رياضيات'),
];

/// بنقرأ ملفات الأصول نفسها ونفكّها لصور — كده الشكل اللي في الصور هو
/// بالظبط الأيقونة اللي في assets/subjects.
Future<Map<String, ui.Image>> _loadAssets(WidgetTester tester) async {
  final out = <String, ui.Image>{};
  for (final (id, _) in _subjects) {
    final bytes = File('assets/subjects/$id.png').readAsBytesSync();
    await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      out[id] = frame.image;
    });
  }
  return out;
}

Future<void> _shoot(WidgetTester tester, String path) async {
  final boundary =
      _shotKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
  // runAsync عشان toImage محتاج وقت حقيقي، خصوصًا وإحنا في نص لمسة.
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(data!.buffer.asUint8List());
  });
}

/// خط أيقونات Material مش محمّل في بيئة التست، فالأيقونات بتطلع مربعات.
/// محتاجينه هنا لأن زرار "رجوع" وأي رمز تاني في الشاشة بيستخدمه.
Future<void> _loadIconFont() async {
  const path =
      '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader('MaterialIcons')
    ..addFont(Future.value(ByteData.sublistView(bytes)));
  await loader.load();
}

Future<void> _pump(WidgetTester tester, Map<String, ui.Image> images) async {
  tester.view.physicalSize = const Size(720, 280);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: RepaintBoundary(
        key: _shotKey,
        child: Scaffold(
          backgroundColor: const Color(0xFF6E7A94),
          body: Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final (id, label) in _subjects)
                  SubjectIconButton(
                    subjectId: id,
                    size: 168,
                    label: label,
                    child: RawImage(
                      image: images[id],
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('frames of the press animation (real subject assets)',
      (tester) async {
    Directory(_outDir).createSync(recursive: true);
    await _loadIconFont();
    final images = await _loadAssets(tester);
    expect(images.length, _subjects.length);
    await _pump(tester, images);
    await tester.pump(const Duration(milliseconds: 20));
    await _shoot(tester, '$_outDir/f00.png');

    // بنضغط الأيقونة اللي في النص، والاتنين التانيين بيفضلوا ساكنين للمقارنة.
    final target = find.byType(SubjectIconButton).at(1);
    final gesture = await tester.startGesture(tester.getCenter(target));

    var i = 1;
    for (final step in [120, 40, 40]) {
      await tester.pump(Duration(milliseconds: step));
      await _shoot(tester, '$_outDir/f${i.toString().padLeft(2, '0')}.png');
      i++;
    }
    await gesture.up();
    for (final step in [60, 60, 60, 80, 100]) {
      await tester.pump(Duration(milliseconds: step));
      await _shoot(tester, '$_outDir/f${i.toString().padLeft(2, '0')}.png');
      i++;
    }
    await tester.pumpAndSettle();
    expect(i, greaterThan(5));
  });
}
