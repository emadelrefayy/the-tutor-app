import 'package:flutter/material.dart';

/// ألوان التطبيق وشكله، في فرعين: لايت ودارك.
///
/// كل لون في التطبيق لازم ييجي من هنا (أو من `Theme.of(context)`)، مفيش لون
/// مكتوب صريح جوه أي ويدجت. من غير القاعدة دي الدارك بيطلع ببقع بيضا.
///
/// البالِت اللي المستخدم وافق عليه، والخطوط: Cairo للعناوين و Readex Pro
/// للنصوص.
class AppTheme {
  const AppTheme._();

  /// ألوان الميداليات (ذهبي/فضي/برونزي): معنى ثابت مش لون ثيم، وعشان كده
  /// موجودة هنا في مكان واحد بدل ما تتكتب جوه شاشة.
  static const Color medalGold = Color(0xFFD4A017);
  static const Color medalSilver = Color(0xFF9AA3A8);
  static const Color medalBronze = Color(0xFFB4703A);

  /// أخضر «متصل دلوقتي» في شارة الحضور.
  static const Color onlineGreen = Color(0xFF2EB872);

  /// خط النصوص. أي TextStyle بيتكتب من الأول لازم ياخد الاسم ده بنفسه،
  /// لأن الستايل الجديد مش بيورّث خط الثيم.
  static const String fontFamily = 'ReadexPro';

  /// خط العناوين.
  static const String headingFontFamily = 'Cairo';

  static const List<String> _fallback = [
    'NotoKufi',
    'Noto Sans Arabic',
    'Roboto',
    'DejaVu Sans',
  ];

  // ---------------------------------------------------------------------
  // الألوان
  // ---------------------------------------------------------------------

  static const ColorScheme lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF17305C),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFE3EEFF),
    onPrimaryContainer: Color(0xFF0D2A5C),
    secondary: Color(0xFF1B62D6),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFDCEAFF),
    onSecondaryContainer: Color(0xFF123F8C),
    tertiary: Color(0xFFE2708A),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFFFE8EE),
    onTertiaryContainer: Color(0xFFA62E4C),
    error: Color(0xFFB3314E),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFF2F7FE),
    onSurface: Color(0xFF0F2140),
    onSurfaceVariant: Color(0xFF5A6B85),
    outline: Color(0xFFCBDCF4),
    outlineVariant: Color(0xFFE4EBF6),
    surfaceContainerHighest: Color(0xFFE4EBF6),
    surfaceContainerHigh: Color(0xFFE9F1FC),
    surfaceContainer: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF7FAFF),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    inverseSurface: Color(0xFF0F2140),
    onInverseSurface: Color(0xFFF2F7FE),
    shadow: Color(0x1A10285A),
    scrim: Color(0x66000000),
  );

  static const ColorScheme darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFA9C4F0),
    onPrimary: Color(0xFF0B1526),
    primaryContainer: Color(0xFF24406E),
    onPrimaryContainer: Color(0xFFDCE8FB),
    secondary: Color(0xFF6E9BE0),
    onSecondary: Color(0xFF0B1526),
    secondaryContainer: Color(0xFF1B2C46),
    onSecondaryContainer: Color(0xFFBFD5F5),
    tertiary: Color(0xFFF0A8B8),
    onTertiary: Color(0xFF3A1220),
    tertiaryContainer: Color(0xFF3A2029),
    onTertiaryContainer: Color(0xFFFFD3DC),
    error: Color(0xFFFFB3BE),
    onError: Color(0xFF4A1020),
    surface: Color(0xFF0E1729),
    onSurface: Color(0xFFEAF0FA),
    onSurfaceVariant: Color(0xFFB3C2D8),
    outline: Color(0xFF2C3D5C),
    outlineVariant: Color(0xFF22314C),
    surfaceContainerHighest: Color(0xFF22314C),
    surfaceContainerHigh: Color(0xFF223252),
    surfaceContainer: Color(0xFF1A2946),
    surfaceContainerLow: Color(0xFF16233C),
    surfaceContainerLowest: Color(0xFF0E1729),
    inverseSurface: Color(0xFFEAF0FA),
    onInverseSurface: Color(0xFF0E1729),
    shadow: Color(0x61000000),
    scrim: Color(0x99000000),
  );

  // ---------------------------------------------------------------------

  static ThemeData light() => _build(lightScheme, Brightness.light);

  static ThemeData dark() => _build(darkScheme, Brightness.dark);

  static ThemeData _build(ColorScheme scheme, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
      fontFamilyFallback: _fallback,
    );

    // العناوين بخط Cairo، والنصوص بخط Readex Pro. الحجم والوزن زي ما كانوا:
    // الخطوة دي ألوان وخطوط بس، مفيش تغيير في المقاسات.
    final text = base.textTheme;
    TextStyle? heading(TextStyle? style, {FontWeight? weight}) => style?.copyWith(
          fontFamily: headingFontFamily,
          fontFamilyFallback: _fallback,
          fontWeight: weight,
        );

    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      textTheme: text.copyWith(
        displayLarge: heading(text.displayLarge),
        displayMedium: heading(text.displayMedium),
        displaySmall: heading(text.displaySmall),
        headlineLarge: heading(text.headlineLarge),
        headlineMedium: heading(text.headlineMedium),
        headlineSmall: heading(text.headlineSmall),
        titleLarge: heading(text.titleLarge),
      ),
      cardTheme: CardThemeData(
        elevation: isDark ? 3 : 2,
        color: scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        shadowColor: scheme.shadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          elevation: 3,
          shadowColor: isDark ? const Color(0xFF0A1220) : const Color(0xFF0D1F3E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: _fallback,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainer,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.outline),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: headingFontFamily,
          fontFamilyFallback: _fallback,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.secondaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: _fallback,
          color: scheme.onInverseSurface,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        selectedColor: scheme.secondaryContainer,
        // من غير اسم الخط هنا، الشيب بياخد خط النظام مش خط التطبيق.
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: _fallback,
          color: scheme.onSurface,
        ),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant),
    );
  }
}
