import 'package:flutter/material.dart';

import '../domain/subject_catalog.dart';

/// أيقونة المادة اللي الطالب بيشوفها.
///
/// **الرمز المصوّر موقوف مؤقتًا** (٢٣/١٢/٢٠٢٦): عماد رفض طقم الصور كله
/// («مش حلوه الأيقونات دي... هات أشكال عدلة»)، فالشاشات مش بتعرضه لحد ما
/// الطقم الجديد يتعتمد. السلوك الآمن دلوقتي: دايرة بلون المادة وجوّاها رمز
/// Material أبيض — واضح على ٤٠ و٦٤ بكسل ومش محتاج صور.
///
/// لما الطقم الجديد يتعتمد: نرجّع الصورة من [subjectIconAsset] هنا وبس،
/// من غير ما نلمس أي شاشة.
class SubjectIcon extends StatelessWidget {
  const SubjectIcon(this.subjectId, {super.key, this.size = 40});

  final String subjectId;
  final double size;

  @override
  Widget build(BuildContext context) {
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
