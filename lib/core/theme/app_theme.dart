import 'package:flutter/material.dart';

import 'kid_palette.dart';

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

  /// دهبي البراند (كلمة «ذا تيوتور» في الهيدر). في اللايت أغمق شوية عشان
  /// يتقري على الخلفية الفاتحة، وفي الدارك أفتح عشان يبان.
  static const Color brandGoldLight = Color(0xFF9A6A12);
  static const Color brandGoldDark = Color(0xFFE7B23F);

  static Color brandGold(Brightness brightness) =>
      brightness == Brightness.dark ? brandGoldDark : brandGoldLight;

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
    // أزرق اللعب الزاهي (٢٣/١٢/٢٠٢٦): بالِت الأطفال، مش الأزرق المكتبي
    // القديم. النص عليه أبيض بتباين ٥٫٦٧:١.
    primary: KidPalette.playBlue,
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: KidPalette.blueTint,
    onPrimaryContainer: KidPalette.blueTintText,
    // أزرق البحر: الدرجة اللي جنبه على العجلة — التفاصيل والتقدّم.
    secondary: KidPalette.seaBlue,
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: KidPalette.seaTint,
    onSecondaryContainer: KidPalette.seaTintText,
    // أخضر الورق: المكافآت والنقاط. النص عليه غامق، مش أبيض.
    tertiary: KidPalette.leafGreen,
    // النص على الأخضر الغامق (٦٫٢٥:١) — الأخضر الفاتح مع الأبيض مش مقروء.
    onTertiary: KidPalette.ink,
    tertiaryContainer: KidPalette.greenTint,
    onTertiaryContainer: KidPalette.greenTintText,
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

  /// دارك «الرمادي الأردوازي» (طلب عماد، ٢٢/١٢/٢٠٢٦).
  ///
  /// التلات ألوان الأساسية اللي حدّدها:
  /// خلفية الشاشة `#1B2026`، الكروت `#242B33`، النص `#E8EBEF`.
  /// الباقي (الحاويات، الحدود، النص الثانوي) مشتق منها على نفس درجة الرمادي،
  /// والأزرق/السماوي/الأخضر فضلوا زي ما هم لأنهم معنى (رابط، تقدم، مكافأة)
  /// مش خلفية.
  ///
  /// قاعدة الجدول: `primary` الفاتح للنصوص والأيقونات بس، ممنوع يبقى خلفية
  /// لنص فاتح. الزر الممتلئ ليه لونه الخاص في [EdgeColors].
  static const ColorScheme darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF8FC7EE),
    onPrimary: Color(0xFF101B24),
    primaryContainer: Color(0xFF2B3A46),
    onPrimaryContainer: Color(0xFFCFE6F7),
    secondary: KidPalette.turquoiseDark,
    onSecondary: Color(0xFF101D26),
    secondaryContainer: Color(0xFF2C3944),
    onSecondaryContainer: Color(0xFFA8D6F0),
    tertiary: KidPalette.leafGreenDark,
    onTertiary: Color(0xFF12261A),
    tertiaryContainer: Color(0xFF2A3A2F),
    onTertiaryContainer: Color(0xFFA9E7B4),
    // خلفية الشاشة.
    surface: Color(0xFF1B2026),
    onSurface: Color(0xFFE8EBEF),
    // الكروت.
    surfaceContainerLowest: Color(0xFF242B33),
    // الحاويات: من الكارت لفوق درجة درجة، كلها رمادي أردوازي.
    surfaceContainerLow: Color(0xFF20262D),
    surfaceContainer: Color(0xFF2A323B),
    surfaceContainerHigh: Color(0xFF323B45),
    surfaceContainerHighest: Color(0xFF3B4550),
    onSurfaceVariant: Color(0xFFB4BEC9),
    // الحدود لازم تبان: #3C4650 كان ١٫٧٠:١ على الخلفية (أقل من ٣:١).
    outline: Color(0xFF606D7A),
    outlineVariant: Color(0xFF2E3740),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF3B0A0A),
    errorContainer: Color(0xFF4A2422),
    onErrorContainer: Color(0xFFFFDAD5),
    inverseSurface: Color(0xFFE8EBEF),
    onInverseSurface: Color(0xFF1B2026),
    shadow: Color(0x66000000),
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
      // باقي أنواع الأزرار: نفس عيلة الأزرق، عشان الشاشة الواحدة درجاتها
      // متقاربة. الحد والنص أزرق اللعب (٥٫٦٧:١ على الكارت الأبيض).
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.primary,
          side: BorderSide(color: scheme.primary, width: 1.6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: _fallback,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: _fallback,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.surfaceContainerLowest,
          foregroundColor: scheme.primary,
          elevation: 3,
          shadowColor: scheme.primary.withValues(alpha: 0.35),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: _fallback,
            fontSize: 16,
            fontWeight: FontWeight.w700,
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
      // الـbottom sheets بتاخد سطحها من الثيم، مش لون مكتوب في الشاشة.
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        modalBackgroundColor: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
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

  /// لايت: الزر الممتلئ = أزرق اللعب الزاهي، ونصه أبيض (٥٫٦٧:١).
  static const EdgeColors light = EdgeColors(
    filledButton: KidPalette.playBlue,
    onFilledButton: Color(0xFFFFFFFF),
    chipActive: KidPalette.playBlue,
    onChipActive: Color(0xFFFFFFFF),
  );

  /// دارك: نفس أزرق اللعب بس أفتح شوية عشان يبان على الغامق (٤٫٨٢:١).
  static const EdgeColors dark = EdgeColors(
    filledButton: KidPalette.playBlueDark,
    onFilledButton: Color(0xFFFFFFFF),
    chipActive: KidPalette.playBlueDark,
    onChipActive: Color(0xFFFFFFFF),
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
