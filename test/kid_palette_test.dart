import 'dart:math' as math;

import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/core/theme/kid_palette.dart';
import 'package:exam_night/features/content/domain/subject_catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// اختبار البالِت: كل زوج (خلفية، نص) مستخدم في زرار لازم يبقى مقروء،
/// والدرجات اللي في الشاشة الواحدة لازم تبقى قريبة من بعضها.
///
/// الألوان الزاهية بتكسر القراية بسهولة، عشان كده الشرط ده مش رأي: بيتقاس
/// بنسبة WCAG الحقيقية، وأي لون جديد يدخل البالِت لازم يعدّي من هنا.
double _channel(double c) =>
    c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _luminance(Color c) =>
    0.2126 * _channel(c.r) + 0.7152 * _channel(c.g) + 0.0722 * _channel(c.b);

/// نسبة التباين بين لونين، زي ما WCAG بتعرّفها (١:١ لأقصى تشابه، ٢١:١ للأبيض
/// والأسود).
double contrastRatio(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

double _hueGap(Color a, Color b) {
  final d = (HSLColor.fromColor(a).hue - HSLColor.fromColor(b).hue).abs();
  return math.min(d, 360 - d);
}

void main() {
  final light = AppTheme.lightScheme;
  final dark = AppTheme.darkScheme;

  group('التباين في الزراير', () {
    test('الزر الممتلئ الفاتح: أبيض على أزرق اللعب', () {
      final ratio =
          contrastRatio(EdgeColors.light.onFilledButton, EdgeColors.light.filledButton);
      expect(ratio, greaterThanOrEqualTo(4.5),
          reason: 'نسبة التباين ${ratio.toStringAsFixed(2)}:1');
    });

    test('نص الزر المحدد (أزرق) على الكارت الأبيض', () {
      final ratio = contrastRatio(light.primary, light.surfaceContainerLowest);
      expect(ratio, greaterThanOrEqualTo(4.5),
          reason: 'نسبة التباين ${ratio.toStringAsFixed(2)}:1');
    });

    test('نص الزر المحدد على خلفية الشاشة', () {
      final ratio = contrastRatio(light.primary, light.surface);
      expect(ratio, greaterThanOrEqualTo(4.5),
          reason: 'نسبة التباين ${ratio.toStringAsFixed(2)}:1');
    });

    test('الزر الثانوي: أبيض على أزرق البحر', () {
      final ratio = contrastRatio(light.onSecondary, light.secondary);
      expect(ratio, greaterThanOrEqualTo(4.5),
          reason: 'نسبة التباين ${ratio.toStringAsFixed(2)}:1');
    });

    test('الأخضر: النص الغامق عليه', () {
      final ratio = contrastRatio(light.onTertiary, light.tertiary);
      expect(ratio, greaterThanOrEqualTo(4.5),
          reason: 'نسبة التباين ${ratio.toStringAsFixed(2)}:1');
    });

    test('الدارك: أبيض على زر اللعب', () {
      final ratio =
          contrastRatio(EdgeColors.dark.onFilledButton, EdgeColors.dark.filledButton);
      expect(ratio, greaterThanOrEqualTo(4.5),
          reason: 'نسبة التباين ${ratio.toStringAsFixed(2)}:1');
    });

    test('الدارك: نص الأزرار المحددة على خلفية الشاشة', () {
      final ratio = contrastRatio(dark.primary, dark.surface);
      expect(ratio, greaterThanOrEqualTo(4.5),
          reason: 'نسبة التباين ${ratio.toStringAsFixed(2)}:1');
    });

    test('كل زوج في البالِت مقروء (مش أقل من ٤٫٥:١)', () {
      final pairs = <String, List<Color>>{
        'أبيض على أزرق اللعب': [Colors.white, KidPalette.playBlue],
        'أبيض على أزرق البحر': [Colors.white, KidPalette.seaBlue],
        'أبيض على الأزرق الغامق': [Colors.white, KidPalette.playBlueDeep],
        'حبر على أخضر الورق': [KidPalette.ink, KidPalette.leafGreen],
        'حبر على النجمة الصفرا': [KidPalette.ink, KidPalette.starYellow],
        'حبر على التفاح الأحمر': [KidPalette.ink, KidPalette.appleRed],
        'أزرق على الحاوية الفاتحة': [
          KidPalette.blueTintText,
          KidPalette.blueTint
        ],
      };
      pairs.forEach((name, colors) {
        final ratio = contrastRatio(colors[0], colors[1]);
        expect(ratio, greaterThanOrEqualTo(4.5),
            reason: '$name = ${ratio.toStringAsFixed(2)}:1');
      });
    });
  });


  group('ألوان المواد (الأيقونة المؤقتة)', () {
    test('كل لون مادة مقروء مع رمز أبيض (٣:١ على الأقل)', () {
      subjectAccent.forEach((id, color) {
        final ratio = contrastRatio(Colors.white, color);
        expect(ratio, greaterThanOrEqualTo(3.0),
            reason: '$id = ${ratio.toStringAsFixed(2)}:1');
      });
    });

    test('كل مادة في الكتالوج عندها صورة أيقونة', () {
      subjectCatalog.forEach((id, entry) {
        expect(entry.asset, isNotNull, reason: '$id مالوش صورة');
      });
    });
  });

  group('الدرجات قريبة من بعضها', () {
    test('زراير الشاشة الواحدة من عيلة أزرق واحدة', () {
      final family = [
        KidPalette.playBlue,
        KidPalette.seaBlue,
        KidPalette.turquoise,
      ];
      for (var i = 0; i < family.length; i++) {
        for (var j = i + 1; j < family.length; j++) {
          final gap = _hueGap(family[i], family[j]);
          expect(gap, lessThanOrEqualTo(KidPalette.analogousMaxHueGap),
              reason: 'الفرق بين $i و$j = ${gap.toStringAsFixed(1)}°');
        }
      }
    });

    test('الرمادي الباهت ممنوع: كل لون في البالِت مشبع', () {
      final vivid = [
        KidPalette.playBlue,
        KidPalette.seaBlue,
        KidPalette.turquoise,
        KidPalette.leafGreen,
        KidPalette.starYellow,
        KidPalette.appleRed,
      ];
      for (final c in vivid) {
        final s = HSLColor.fromColor(c).saturation;
        expect(s, greaterThanOrEqualTo(0.5),
            reason: 'التشبّع ${(s * 100).toStringAsFixed(0)}% في $c');
      }
    });
  });
}
