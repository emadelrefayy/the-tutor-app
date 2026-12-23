import 'package:flutter/material.dart';

import '../domain/subject_catalog.dart';

/// أيقونة المادة اللي الطالب بيشوفها.
///
/// الصورة المعتمدة (v6): رمز أبيض في حلة مدورة مبهجة، بإضاءة من فوق شمال
/// وطبقة جلوس — قرار عماد ٢٣/١٢/٢٠٢٦ («استخدم أول صورة دي مع الحركة»).
///
/// لو مادة مش في الكتالوج (مادة جديدة من السيرفر) بنرجع للدايرة والرمز
/// المؤقت، عشان الشاشة متبقاش فاضية.
class SubjectIcon extends StatelessWidget {
  const SubjectIcon(this.subjectId, {super.key, this.size = 40});

  final String subjectId;
  final double size;

  @override
  Widget build(BuildContext context) {
    final asset = subjectIconAsset(subjectId);
    if (asset != null) {
      // الحلة والحواف المدورة جوّه الصورة نفسها، فمفيش قص هنا.
      return Image.asset(
        asset,
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: subjectColor(subjectId),
        shape: BoxShape.circle,
      ),
      child: Icon(
        subjectIcon(subjectId),
        size: size * 0.58,
        color: Colors.white,
      ),
    );
  }
}
