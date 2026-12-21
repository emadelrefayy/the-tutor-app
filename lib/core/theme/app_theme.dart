import 'package:flutter/material.dart';

/// ألوان التطبيق وشكله، في فرعين: لايت ودارك.
///
/// كل لون في التطبيق لازم ييجي من هنا (أو من `Theme.of(context)`)، مفيش لون
/// مكتوب صريح جوه أي ويدجت. من غير القاعدة دي الدارك بيطلع ببقع بيضا.
///
/// البالِت: «إيدج» (لایت + دارك) اللي العميل اعتمده، وكل هيكس هنا منقول
/// حرفيًا من جدول Material 3 بتاعه. الخطوط: Cairo للعناوين و Readex Pro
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

  /// لايت «إيدج». الهيكسات منقولة حرفيًا من جدول العميل.
  static const ColorScheme lightScheme = ColorScheme(
    brightness: Brightness.light,
    // أزرق أساسي: للنصوص والأيقونات والعناوين.
    primary: Color(0xFF0C59A4),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFE1F1FC),
    onPrimaryContainer: Color(0xFF0B4C8A),
    // سماوي: التفاصيل والتقدّم والرسوم.
    secondary: Color(0xFF1B9DE2),
    onSecondary: Color(0xFF04283C),
    secondaryContainer: Color(0xFFDDF2FB),
    onSecondaryContainer: Color(0xFF0B5A85),
    // أخضر: المكافآت والنقاط.
    tertiary: Color(0xFF2E9E43),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFE6F7E6),
    onTertiaryContainer: Color(0xFF22713A),
    // خلفية الشاشة.
    surface: Color(0xFFF3F8FE),
    onSurface: Color(0xFF0B2A4A),
    // الكروت البيضاء وشريحة/مستوى.
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainer: Color(0xFFE8F4FC),
    // النص الثانوي.
    onSurfaceVariant: Color(0xFF3F5878),
    outline: Color(0xFFC9E1F2),
    outlineVariant: Color(0xFFD8EAF7),
    error: Color(0xFFB3314E),
    onError: Color(0xFFFFFFFF),
    // ---- أدوار الجدول ما سمّاهاش، وخدناها من ألوانه هو نفسه ----
    // حاوية أفتح من الكارت شوية: نفس «حاوية فاتحة» اللي في البالِت.
    surfaceContainerLow: Color(0xFFF3F8FE),
    surfaceContainerHigh: Color(0xFFE1F1FC),
    surfaceContainerHighest: Color(0xFFD8EAF7),
    // حاوية الخطأ: وردي فاتح مبني على لون الخطأ.
    errorContainer: Color(0xFFFBE4E8),
    onErrorContainer: Color(0xFFB3314E),
    inverseSurface: Color(0xFF0B2A4A),
    onInverseSurface: Color(0xFFF3F8FE),
    shadow: Color(0x1A0B2A4A),
    scrim: Color(0x66000000),
  );

  /// دارك «إيدج». الهيكسات منقولة حرفيًا من جدول العميل.
  ///
  /// قاعدة الجدول: `primary` الفاتح (#7CC4F2) للنصوص والأيقونات بس، ممنوع
  /// يبقى خلفية لنص أبيض. الزر الممتلئ ليه لونه الخاص في [EdgeColors].
  static const ColorScheme darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF7CC4F2),
    onPrimary: Color(0xFF08243C),
    primaryContainer: Color(0xFF16304A),
    onPrimaryContainer: Color(0xFFBFE0F7),
    secondary: Color(0xFF4FA3D8),
    onSecondary: Color(0xFF06202F),
    secondaryContainer: Color(0xFF142A42),
    onSecondaryContainer: Color(0xFF8FD3F5),
    tertiary: Color(0xFF9BE3A8),
    onTertiary: Color(0xFF0B2A16),
    tertiaryContainer: Color(0xFF16351F),
    onTertiaryContainer: Color(0xFF9BE3A8),
    surface: Color(0xFF08131F),
    onSurface: Color(0xFFE9F3FC),
    surfaceContainerLowest: Color(0xFF122234),
    surfaceContainer: Color(0xFF182C42),
    onSurfaceVariant: Color(0xFFAEC5DB),
    outline: Color(0xFF263D56),
    outlineVariant: Color(0xFF1B3450),
    error: Color(0xFFFFB3BE),
    onError: Color(0xFF3A0A14),
    // ---- أدوار الجدول ما سمّاهاش، وخدناها من ألوانه هو نفسه ----
    surfaceContainerLow: Color(0xFF122234),
    surfaceContainerHigh: Color(0xFF1B3450),
    surfaceContainerHighest: Color(0xFF263D56),
    errorContainer: Color(0xFF4A1220),
    onErrorContainer: Color(0xFFFFB3BE),
    inverseSurface: Color(0xFFE9F3FC),
    onInverseSurface: Color(0xFF08131F),
    shadow: Color(0x61000000),
    scrim: Color(0x99000000),
  );

  // ---------------------------------------------------------------------

  static ThemeData light() => _build(lightScheme, Brightness.light);

  static ThemeData dark() => _build(darkScheme, Brightness.dark);

  static ThemeData _build(ColorScheme scheme, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final edge = isDark ? EdgeColors.dark : EdgeColors.light;
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
      fontFamilyFallback: _fallback,
      extensions: [edge],
    );

    // العناوين بخط Cairo، والنصوص بخط Readex Pro. الحجم والوزن زي ما كانوا:
    // الخطوة دي ألوان وخطوط بس، مفيش تغيير في المقاسات.
    final text = base.textTheme;
    TextStyle? heading(TextStyle? style, {FontWeight? weight}) =>
        style?.copyWith(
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
        // الكارت = surfaceContainerLowest بالحرف من جدول العميل: أبيض في
        // اللايت و#122234 في الدارك، والفصل عن الخلفية بيجي من البوردر
        // (outline) مش من فرق لون بسيط.
        color: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        shadowColor: scheme.shadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: scheme.outline),
        ),
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          // في الدارك الزر الممتلئ ليه لون أغمق من primary، عشان primary
          // الفاتح ممنوع يبقى خلفية لنص فاتح.
          backgroundColor: edge.filledButton,
          foregroundColor: edge.onFilledButton,
          elevation: 3,
          shadowColor: scheme.shadow,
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
        backgroundColor: scheme.surfaceContainerLowest,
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
        // الشيب المفعّل لونه صريح من البالِت، مش لون ثانوي باهت.
        selectedColor: edge.chipActive,
        // من غير اسم الخط هنا، الشيب بياخد خط النظام مش خط التطبيق.
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: _fallback,
          color: scheme.onSurface,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: _fallback,
          color: edge.onChipActive,
          fontWeight: FontWeight.w600,
        ),
        checkmarkColor: edge.onChipActive,
        side: BorderSide(color: scheme.outlineVariant),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant),
    );
  }
}

/// الأدوار اللي البالِت سمّاها بره ColorScheme: الزر الممتلئ والشيب المفعّل.
///
/// في الدارك دول مش `primary`، لأن `primary` الفاتح للنصوص والأيقونات بس.
@immutable
class EdgeColors extends ThemeExtension<EdgeColors> {
  const EdgeColors({
    required this.filledButton,
    required this.onFilledButton,
    required this.chipActive,
    required this.onChipActive,
  });

  final Color filledButton;
  final Color onFilledButton;
  final Color chipActive;
  final Color onChipActive;

  /// لايت: الزر الممتلئ = الأزرق الأساسي، ونصه أبيض (تباين 7:1 في جدول العميل).
  static const EdgeColors light = EdgeColors(
    filledButton: Color(0xFF0C59A4),
    onFilledButton: Color(0xFFFFFFFF),
    chipActive: Color(0xFF0C59A4),
    onChipActive: Color(0xFFFFFFFF),
  );

  /// دارك: الزر الممتلئ #1A5E9E ونصه #F4FBFF (8.8:1)، مش #7CC4F2.
  static const EdgeColors dark = EdgeColors(
    filledButton: Color(0xFF1A5E9E),
    onFilledButton: Color(0xFFF4FBFF),
    chipActive: Color(0xFF1A5E9E),
    onChipActive: Color(0xFFF4FBFF),
  );

  /// الألوان دي للقراءة من أي ويدجت: `EdgeColors.of(context).onFilledButton`.
  static EdgeColors of(BuildContext context) =>
      Theme.of(context).extension<EdgeColors>() ?? light;

  @override
  EdgeColors copyWith({
    Color? filledButton,
    Color? onFilledButton,
    Color? chipActive,
    Color? onChipActive,
  }) {
    return EdgeColors(
      filledButton: filledButton ?? this.filledButton,
      onFilledButton: onFilledButton ?? this.onFilledButton,
      chipActive: chipActive ?? this.chipActive,
      onChipActive: onChipActive ?? this.onChipActive,
    );
  }

  @override
  EdgeColors lerp(EdgeColors? other, double t) {
    if (other == null) return this;
    return EdgeColors(
      filledButton: Color.lerp(filledButton, other.filledButton, t)!,
      onFilledButton: Color.lerp(onFilledButton, other.onFilledButton, t)!,
      chipActive: Color.lerp(chipActive, other.chipActive, t)!,
      onChipActive: Color.lerp(onChipActive, other.onChipActive, t)!,
    );
  }
}
