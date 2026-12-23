import 'package:flutter/material.dart';

import '../domain/subject_catalog.dart';
import 'subject_icon.dart';

/// أيقونة مادة بتتحرك مع لمس الطالب — على روح Liquid Glass.
///
/// الفكرة (طلب عماد ٢٣/١٢): الأيقونة مش صورة ساكنة. لما الطالب يدوس عليها:
/// - تنضغط وتفرد شوية (squash & stretch): تبقى أعرض وأقصر شوية.
/// - اللمعة اللي فوق تتحرك مع اللمس (تكة الضوء).
/// - ترجع لمكانها بارتداد ناعم (bounce) مش بخط مستقيم.
///
/// الحركة قصيرة (١٥٠–٢٤٠ مللي) عشان تبان سريعة وخفيفة مش لعبة.
/// من غير أي باكدج زيادة: AnimationController عادي.
class SubjectIconButton extends StatefulWidget {
  const SubjectIconButton({
    super.key,
    required this.subjectId,
    this.size = 40,
    this.onTap,
    this.label,
    this.child,
  });

  /// مفتاح الشكل نفسه — الاختبار بيمسك منه الحركة.
  static const Key pressKey = Key('subject-icon-press');
  static const Key glossKey = Key('subject-icon-gloss');

  /// مدة الضغط ومدة الرجوع — الاختبار بيتأكد إنهم في المدى المطلوب.
  static const Duration pressDuration = Duration(milliseconds: 150);
  static const Duration releaseDuration = Duration(milliseconds: 240);

  final String subjectId;
  final double size;
  final VoidCallback? onTap;

  /// اسم المادة لقارئ الشاشة (مش بيتعرض).
  final String? label;

  /// لو اتبعت، بيتحط جوه الحلة بدل رمز Material — بيستخدموه هارنس الصور
  /// عشان يعرض أصول المواد الحقيقية بدل رموز النظام المؤقتة.
  final Widget? child;

  @override
  State<SubjectIconButton> createState() => _SubjectIconButtonState();
}

class _SubjectIconButtonState extends State<SubjectIconButton>
    with SingleTickerProviderStateMixin {
  /// 0 = مرتاحة، 1 = مضغوطة، وأقل من صفر بسيط في الارتداد.
  late final AnimationController _press = AnimationController(
    vsync: this,
    duration: SubjectIconButton.pressDuration,
  );

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  void _onDown(TapDownDetails _) {
    // الضغط سريع ومباشر.
    _press.animateTo(1,
        duration: SubjectIconButton.pressDuration, curve: Curves.easeOutCubic);
  }

  void _release() {
    // الرجوع بارتداد ناعم: elasticOut بيرجع القيمة تحت الصفر شوية
    // فالرمز يبان كأنه بيتنطّط ويثبت.
    _press.animateBack(0,
        duration: SubjectIconButton.releaseDuration, curve: Curves.elasticOut);
  }

  /// اللي جوه الحلة: صورة المادة المعتمدة (v6)، ولو المادة مش في الكتالوج
  /// بنرجع لرمز Material — نفس قاعدة [SubjectIcon].
  Widget _content() {
    final asset = subjectIconAsset(widget.subjectId);
    if (asset != null) {
      return Image.asset(
        asset,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
      );
    }
    return Icon(
      subjectIcon(widget.subjectId),
      size: widget.size * 0.58,
      color: Colors.white,
    );
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(widget.size * 0.30);
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _onDown,
        onTapUp: (_) => _release(),
        onTapCancel: _release,
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _press,
          builder: (context, child) {
            // الارتداد بيتسمح له ينزل تحت الصفر شوية، بس بنقصّه
            // عشان ما يبقاش مبالغ فيه.
            final v = _press.value.clamp(-0.22, 1.0);
            // squash: أعرض وأقصر وقت الضغط.
            final sx = 1 + 0.06 * v;
            final sy = 1 - 0.10 * v;
            return Transform(
              key: SubjectIconButton.pressKey,
              alignment: Alignment.center,
              transform: Matrix4.diagonal3Values(sx, sy, 1),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // الحلة الأساسية للرمز.
                  ClipRRect(
                    borderRadius: radius,
                    child: Container(
                      width: widget.size,
                      height: widget.size,
                      color: subjectColor(widget.subjectId),
                      child: widget.child ?? _content(),
                    ),
                  ),
                  // غلاف اللمعة: بيلمع أكتر وبيتحرك مع اللمس.
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ClipRRect(
                        borderRadius: radius,
                        child: Align(
                          key: SubjectIconButton.glossKey,
                          alignment: Alignment(
                            -0.35 + 0.30 * v,
                            -0.85 + 0.35 * v,
                          ),
                          child: FractionallySizedBox(
                            widthFactor: 0.62,
                            heightFactor: 0.34,
                            child: Opacity(
                              opacity: 0.22 + 0.30 * v.clamp(0.0, 1.0),
                              // تدرّج دائري بيدوب من النص للحواف: لمعة ناعمة
                              // من غير حافة ظاهرة.
                              child: const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: RadialGradient(
                                    center: Alignment(-0.2, -0.3),
                                    radius: 0.75,
                                    colors: [Colors.white, Colors.transparent],
                                    stops: [0.0, 1.0],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
