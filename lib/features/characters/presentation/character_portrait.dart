import 'package:flutter/material.dart';

import '../domain/character.dart';

/// صورة الشخصية في كارت المعرض: قص نصف-جسم (راس وكتفين) في عمود رأسي.
///
/// ليه مش `BoxFit.cover`؟ لأن صور الشخصيات صور كاملة (من الراس للجزمة)،
/// و`cover` في عمود ضيق بيعرض الجسم كله صغير. عشان نوصل لنصف الجسم بنكبّر
/// الصورة ونقصّها من تحت.
///
/// كل شخصية ليها إعدادين خاصين بيها: التكبير والمسافة اللي فوق الصورة. الصور
/// مرسومة بأطوال ومسافات مختلفة فوق الراس، فلو الكل واخد نفس الرقم راس حد
/// تتقطع وحد تطلع في النص. الأرقام اتظبطت من قياس أعلى نقطة في الشعر ونص
/// الوش في كل صورة، وبعدين اتشافوا بعين على سكرين شوت في الوضعين.
class CharacterPortrait extends StatelessWidget {
  const CharacterPortrait({
    super.key,
    required this.character,
    required this.mood,
    required this.width,
    this.corners,
  });

  final Character character;
  final CharacterMood mood;

  /// عرض العمود اللي الصورة بتاخده (الكارت هو اللي بيحسبها).
  final double width;

  /// أركان الپانل. الافتراضي: الحرف الداخلي بس متقوّس، لأن الپانل ملزوق في
  /// حرف الكارت. في كارت السؤال الپانل واقف لوحده، فبنديله أركان متقوّسة من
  /// الناحيتين.
  final BorderRadiusDirectional? corners;

  /// نسبة عرض الصورة من عرض الكارت. الباقي للنص.
  static const double widthFraction = 0.35;

  /// عرض جسم الشخصية كنسبة من عرض ملفها.
  ///
  /// مقيس من قناة الشفافية في `idle.png` (أول بكسل مش شفاف لآخر بكسل) — مش
  /// تقدير. الملفات فيها فراغ شفاف كبير على الجانبين، وده اللي بيخلي الصورة
  /// «مش في النص» أو التيشيرت بيتقطع لو التكبير اتظبط بالعين.
  static const Map<String, double> _bodyWidthFraction = {
    'salim': 209 / 459,
    'salim_azhar': 238 / 523,
    'yahya': 185 / 544,
    'roma': 193 / 451,
    'mouka': 209 / 577,
  };

  /// لأي شخصية جديدة لسه مش مقيسة.
  static const double _defaultBodyWidthFraction = 0.40;

  /// قد إيه الپانل أعرض من الجسم: ١٫١٥ = هامش ١٥٪ على كل جنب.
  static const double _panelMargin = 1.15;

  /// مسافة فاضية فوق الصورة بتنزّل الراس تحت شوية.
  static const double _topGap = 8;

  /// خلفية پانل الصورة في الوضع الفاتح. في الدارك بتاخد لون من الثيم
  /// (surfaceContainerHighest) عشان ما تبقاش مستطيل أبيض ساطع جوه كارت غامق.
  static const Color _lightBackdrop = Color(0xFFFFFFFF);

  /// حرف پانل الصورة من الناحية اللي جوه الكارت.
  static const BorderRadiusDirectional _innerCorners =
      BorderRadiusDirectional.horizontal(end: Radius.circular(20));

  @override
  Widget build(BuildContext context) {
    final bodyWidth =
        _bodyWidthFraction[character.id] ?? _defaultBodyWidthFraction;
    // التكبير اللي بيخلي عرض الجسم + الهامش هو عرض الپانل بالظبط.
    final zoom = 1 / (bodyWidth * _panelMargin);
    final corners = this.corners ?? _innerCorners;
    final path = character.artFor(mood);

    // پانل بلون من الثيم ورا الصورة: حواف الرسومات ناعمة (نص شفافة ونص
    // فاتحة)، فمن غير پانل الحافة كانت بتتقري كخلفية باهتة على الكارت في
    // الدارك. بالپانل بقت خط مقصود وواضح.
    // الدارك: الپانل أبيض بالطلب، مش لون من الثيم. الرسومات نفسها فيها
    // بقايا هالة فاتحة حوالين الجسم، ولو الپانل غامق الهالة بتبان كأنها عيب
    // في الكارت. على أبيض الرسم بيركب طبيعي.
    // ده اللون الوحيد في التطبيق اللي مش جاي من الثيم، وده عن قصد.
    // أبيض في الوضعين، بالطلب: الرسومات نفسها فيها بقايا هالة فاتحة، وعلى
    // خلفية غامقة كانت بتبان كعيب في الكارت. على أبيض الرسم بيركب طبيعي.
    // أبيض في الوضعين، بالطلب: الرسومات نفسها فيها بقايا هالة فاتحة، وعلى
    // خلفية غامقة كانت بتبان كعيب في الكارت. على أبيض الرسم بيركب طبيعي.
    const panel = _lightBackdrop;

    return DecoratedBox(
      decoration: BoxDecoration(color: panel, borderRadius: corners),
      child: ClipRRect(
        borderRadius: corners,
        // مفيش تلاشي (fade) تحت: جرّبناه وكان بيعمل شريط فاتح عريض آخر
        // الپانل، لأن القميص لما بيبقى نص شفاف فوق پانل فاتح بيدّي رمادي مش
        // لون الپانل. القص الحاد عند حرف الپانل نفسه بيبان زي قص صورة.
        child: OverflowBox(
          // الصورة فوق: بنشوف أول جزء منها بس، والباقي بيتقص من تحت.
          alignment: Alignment.topCenter,
          minWidth: 0,
          maxWidth: double.infinity,
          minHeight: 0,
          maxHeight: double.infinity,
          child: Padding(
            padding: const EdgeInsets.only(top: _topGap),
            child: SizedBox(
              width: width * zoom,
              child: Image.asset(
                path,
                fit: BoxFit.fitWidth,
                filterQuality: FilterQuality.medium,
                errorBuilder: (context, error, stack) =>
                    _MissingPortrait(name: character.name),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// لو ملف الرسم ناقص: دايرة بحرف الاسم بدل ما الكارت يطلع فاضي.
class _MissingPortrait extends StatelessWidget {
  const _MissingPortrait({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.center,
      child: Container(
        width: 72,
        height: 72,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          shape: BoxShape.circle,
        ),
        child: Text(
          name.isEmpty ? '؟' : name.characters.first,
          style: theme.textTheme.headlineSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
