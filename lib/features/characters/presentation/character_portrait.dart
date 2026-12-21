import 'package:flutter/material.dart';

import '../domain/character.dart';

/// صورة الشخصية في كارت المعرض: قص نصف-جسم (راس وكتفين) في عمود رأسي.
///
/// ليه مش `BoxFit.cover`؟ لأن صور الشخصيات صور كاملة (من الراس للجزمة)،
/// و`cover` في عمود ضيق بيعرض الجسم كله صغير. عشان نوصل لنصف الجسم بنكبّر
/// الصورة ونقصّها من تحت (OverflowBox + ClipRect).
///
/// كل شخصية ليها نقطة قص خاصة بيها: الصور مرسومة بأطوال ومسافات مختلفة فوق
/// الراس، فلو الكل واخد نفس النقطة راس حد تتقطع وحد تطلع في النص. الأرقام
/// تحت اتظبطت بالنظر على سكرين شوت لكل شخصية في الوضعين.
class CharacterPortrait extends StatelessWidget {
  const CharacterPortrait({
    super.key,
    required this.character,
    required this.mood,
    required this.width,
  });

  final Character character;
  final CharacterMood mood;

  /// عرض العمود اللي الصورة بتاخده (الكارت هو اللي بيحسبها).
  final double width;

  /// نسبة عرض الصورة من عرض الكارت. الباقي للنص.
  static const double widthFraction = 0.35;

  /// إعدادات القص الافتراضية لأي شخصية جديدة.
  static const _Crop _default = _Crop(zoom: 2.5, topGap: 10);

  /// قص كل شخصية على حدة.
  ///
  /// الأرقام مش من الاختيار: قِسنا في كل صورة أعلى نقطة في الشعر ونص الوش،
  /// وحسبنا التكبير اللي بيعرض أول ٤٠٪ من طول الصورة (راس وكتفين)، والمسافة
  /// فوق اللي بتنزّل الراس لنسبة ١١٪ من الكارت عشان ما تبقاش لازقة في الحرف.
  static const Map<String, _Crop> _crops = {
    'roma': _Crop(zoom: 2.5, topGap: 10),
    'mouka': _Crop(zoom: 3.2, topGap: 6),
    'salim': _Crop(zoom: 2.5, topGap: 16),
    'yahya': _Crop(zoom: 3.0, topGap: 10),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final crop = _crops[character.id] ?? _default;
    final path = character.artFor(mood);

    return ClipRect(
      // الشفافية في آخر الصورة عشان الجسم ما يتقطعش بخط حاد.
      child: ShaderMask(
        // أي لون مصمت بيشتغل هنا، هو قناع مش لون ظاهر.
        shaderCallback: (rect) => LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            theme.colorScheme.onSurface,
            theme.colorScheme.onSurface,
            theme.colorScheme.onSurface.withValues(alpha: 0),
          ],
          stops: const [0, 0.92, 1],
        ).createShader(rect),
        blendMode: BlendMode.dstIn,
        child: OverflowBox(
          // الصورة فوق: بنشوف أول جزء منها بس، والباقي بيتقص من تحت.
          alignment: Alignment.topCenter,
          minWidth: 0,
          maxWidth: double.infinity,
          minHeight: 0,
          maxHeight: double.infinity,
          child: Padding(
            padding: EdgeInsets.only(top: crop.topGap),
            child: SizedBox(
              width: width * crop.zoom,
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

/// تكبير الصورة والمسافة اللي فوقها.
class _Crop {
  const _Crop({required this.zoom, required this.topGap});

  /// قد إيه الصورة مكبّرة عن عرض العمود. كل ما زاد، كل ما شفنا جزء أقل
  /// من الجسم (راس وكتفين بس).
  final double zoom;

  /// مسافة فاضية فوق الصورة بتنزّل الراس تحت شوية.
  final double topGap;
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
