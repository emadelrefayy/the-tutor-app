// أرقام التباين في الوضع الغامق: كل زوج (نص/سطح) بنسبة WCAG.
import 'dart:math' as math;

import 'package:exam_night/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _lum(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double ratio(Color fg, Color bg) {
  final a = _lum(fg), b = _lum(bg);
  final hi = math.max(a, b), lo = math.min(a, b);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('نسب التباين في الوضع الغامق', () {
    final s = AppTheme.dark().colorScheme;
    final pairs = <String, List<Color>>{
      'onSurface / surface': [s.onSurface, s.surface],
      'onSurface / dialog+sheet': [s.onSurface, s.surfaceContainerLowest],
      'onSurfaceVariant / dialog+sheet': [s.onSurfaceVariant, s.surfaceContainerLowest],
      'onSurfaceVariant / surfaceContainer': [s.onSurfaceVariant, s.surfaceContainer],
      'onPrimary / primary': [s.onPrimary, s.primary],
      'onPrimaryContainer / primaryContainer': [s.onPrimaryContainer, s.primaryContainer],
      'onSecondaryContainer / secondaryContainer': [s.onSecondaryContainer, s.secondaryContainer],
      'onErrorContainer / errorContainer': [s.onErrorContainer, s.errorContainer],
      'error / surface': [s.error, s.surface],
      'Colors.red / surface (نص الخطأ المكتوب في الكود)': [Colors.red, s.surface],
      'onInverseSurface / inverseSurface (snackbar)': [s.onInverseSurface, s.inverseSurface],
      'outline / surface': [s.outline, s.surface],
    };
    for (final e in pairs.entries) {
      final r = ratio(e.value[0], e.value[1]);
      final mark = r >= 4.5 ? 'AA ✓' : (r >= 3.0 ? 'AA كبير فقط' : 'فاشل ✗');
      // ignore: avoid_print
      print('${e.key.padRight(48)} ${r.toStringAsFixed(2)}  $mark');
    }
  });
}
