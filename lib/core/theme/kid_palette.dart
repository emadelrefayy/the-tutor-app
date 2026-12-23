import 'package:flutter/material.dart';

/// بالِت الأطفال: ألوان زاهية مبهجة، مش درجات باهتة ولا رمادي.
///
/// طلب عماد (٢٣/١٢/٢٠٢٦): «دي لعبة أطفال من سنة أولى لسنة ستة، فخليك في
/// تكني كلر... واستعمل الاسكيمات قريبة من بعضها». يعني الألوان مشبعة
/// وواضحة، والدرجات اللي في الشاشة الواحدة من عيلة واحدة على عجلة الألوان
/// (أزرق → أزرق سماوي → تركواز)، مش كل زر من قارة تانية.
///
/// المصادر (باليتات منشورة لتطبيقات أطفال، مش تقدير مني):
/// - Kids Learning App palette — https://everyhexcode.com/palettes/kids-learning-app
///   (Play Blue #3B5BDB، Star Yellow #FFCC33، Apple Red #FF6B6B،
///   Leaf Green #2FBF71، Ink #23263A) وفيه جدول تباين لكل زوج.
/// - Kids App Color Palettes (UIColorBlocks) — https://uicolorblocks.com/palettes/kids
///   (عيلة Sea Turtle: #0077B6 / #0096C7 / #48CAE4، وقاعدة إن زر الحركة
///   الرئيسي مشبع والنص عليه واضح).
/// - KidLearn Design System (٥–١٢ سنة) — https://designmd.ai/chef/kidlearn
///   (أزرق ثانوي #3B82F6، أصفر مكافآت #FACC15، أخضر صح #22C55E).
///
/// قاعدة التباين: كل زوج (خلفية الزر، لون النص) هنا متقاس فعليًا بنسبة
/// WCAG، ومفيش زوج تحت ٤٫٥:١. الاختبار `test/kid_palette_test.dart` بيتأكد
/// من ده، فمفيش لون جديد يدخل من غير ما يتقاس.
class KidPalette {
  const KidPalette._();

  // ---------------------------------------------------------------- الزراير --

  /// أزرق اللعب — زر الحركة الرئيسي. النص عليه أبيض (٥٫٦٧:١).
  static const Color playBlue = Color(0xFF3B5BDB);

  /// أزرق البحر — الزر الثانوي، جنب الأول على العجلة. النص أبيض (٤٫٨٧:١).
  static const Color seaBlue = Color(0xFF0077B6);

  /// تركواز — التالت في نفس العيلة، للمسات والتقدّم. النص عليه غامق.
  static const Color turquoise = Color(0xFF0096C7);

  /// أزرق غامق للتحويم/الضغط (٧٫٥٩:١ مع الأبيض).
  static const Color playBlueDeep = Color(0xFF2F49B8);

  // ------------------------------------------------------- ألوان المعاني ----

  /// أخضر «صح/مكافأة». خلفية بنص غامق (٦٫٢٥:١) — ممنوع نص أبيض عليه.
  static const Color leafGreen = Color(0xFF2FBF71);

  /// أصفر النجمة والتكريم. نص غامق عليه (٩٫٨٩:١).
  static const Color starYellow = Color(0xFFFFCC33);

  /// أحمر الخطأ. نص غامق عليه (٥٫٣٧:١) — الأبيض عليه ٢٫٧٨:١ وممنوع.
  static const Color appleRed = Color(0xFFFF6B6B);

  /// الحبر: نص غامق على الألوان الفاتحة (١٤٫٣٢:١ على الكريمي).
  static const Color ink = Color(0xFF23263A);

  /// خلفية كريمي دافئة (ورق الكشكول) — بتستخدم في الكروت الملوّنة.
  static const Color cream = Color(0xFFFFFAF0);

  // ------------------------------------------------------------- الحاويات ---

  /// حاوية فاتحة من نفس عيلة الأزرق (خلفية زر tonal، شيب مفعّل...).
  static const Color blueTint = Color(0xFFE6E9FF);
  static const Color blueTintText = Color(0xFF26308F);
  static const Color seaTint = Color(0xFFDFF3FF);
  static const Color seaTintText = Color(0xFF00527F);
  static const Color greenTint = Color(0xFFDCF7E7);
  static const Color greenTintText = Color(0xFF14532D);

  // ---------------------------------------------------------------- الدارك ---

  /// في الدارك الأزرق بيفتح شوية عشان يبان على الخلفية الغامقة، ونصه أبيض
  /// (٤٫٨٢:١).
  static const Color playBlueDark = Color(0xFF4A66E8);
  static const Color seaBlueDark = Color(0xFF3FA9E0);
  static const Color turquoiseDark = Color(0xFF48CAE4);
  static const Color leafGreenDark = Color(0xFF4ADE80);
  static const Color starYellowDark = Color(0xFFFACC15);
  static const Color appleRedDark = Color(0xFFFF8A8A);

  /// الفرق في الدرجة (hue) اللي بنعتبره «قريب». ٦٠° = تلات ألوان متجاورة
  /// على العجلة، وده اللي بيتقاس في التست.
  static const double analogousMaxHueGap = 60;
}
