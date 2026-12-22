// صورة مقارنة: نفس المعادلة بأرقام عربية وأرقام لاتينية جنب بعض.
// flutter test tool/screens/bidi_control_shot.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:exam_night/core/l10n/bidi_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    for (final entry in {
      'ReadexPro': 'assets/fonts/ReadexPro-Regular.ttf',
      'Cairo': 'assets/fonts/Cairo-Regular.ttf',
      'Tajawal': 'assets/fonts/Tajawal-Regular.ttf',
      'Roboto': 'assets/fonts/ReadexPro-Regular.ttf',
    }.entries) {
      final file = File(entry.value);
      if (!file.existsSync()) continue;
      final loader = FontLoader(entry.key)
        ..addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)));
      await loader.load();
    }
  });

  testWidgets('bidi control', (tester) async {
    tester.view.physicalSize = const Size(900, 620);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const prompts = [
      '٢٠ ÷ ٤ = ؟',
      '20 ÷ 4 = ?',
      'ما ناتج ١٢ − ٥ ؟',
      'ما ناتج 12 - 5 ?',
      'أوجد قيمة التعبير: ٣٠ × ٢٫٥ + ٤٧٫١٨ − ٣٫١٢ ÷ ٠٫١ = ______',
      '--- علامة: السطر اللي بعده لازم يبقى ٢٠ ÷ ٤ = ؟ ---',
    ];
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(
          key: const ValueKey('shot-root'),
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.all(16),
            child: DefaultTextStyle(
              style: const TextStyle(fontSize: 24, color: Colors.black, fontFamily: 'ReadexPro'),
              child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final p in prompts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: mathText(p, style: const TextStyle(fontSize: 24, color: Colors.black, fontFamily: 'ReadexPro')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    final boundary = tester.firstRenderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('shot-root')));
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/bidi_control.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
  });
}
