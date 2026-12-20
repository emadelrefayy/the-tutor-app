import 'package:flutter/material.dart';

/// A bright, high-contrast theme that reads well on a school phone.
class AppTheme {
  const AppTheme._();

  static const Color seed = Color(0xFF2E7D6F);
  static const Color gold = Color(0xFFF2B138);

  /// الاسم اللي الخط بيتسجّل بيه في pubspec، في مكان واحد.
  ///
  /// أي TextStyle بيتكتب من الأول (مش متفرّع من textTheme) لازم ياخد الاسم
  /// ده بنفسه: الستايل الجديد مش بيورّث خط الثيم، فبيقع على خط الموبايل.
  /// ده اللي كان بيخلي عنوان الشاشات يطلع مربعات على جهاز مفيهوش خط عربي.
  static const String fontFamily = 'Tajawal';

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      // One font ships with the app and every style uses it, so Arabic and the
      // digits read the same on every phone. The fallbacks cover anything this
      // font is missing.
      fontFamily: fontFamily,
      // The app draws Arabic with the device font, and falls back to these for
      // anything the device font is missing: the blank in a fill-in question is
      // six underscores, and the round shows "!" and "✓". A phone whose font
      // lacks them must not paint boxes in the middle of a question.
      fontFamilyFallback: const [
        'NotoKufi',
        'Noto Sans Arabic',
        'Roboto',
        'DejaVu Sans',
      ],
      scaffoldBackgroundColor: const Color(0xFFF7F4EE),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: scheme.primaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
    );
  }
}
