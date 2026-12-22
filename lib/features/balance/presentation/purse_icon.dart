import 'package:flutter/material.dart';

/// أيقونة الخزنة (الرصيد) — مرسومة بالكود مش صورة.
///
/// كانت صورة PNG مسطّحة (`assets/icon/safe.png`) وبتطلع باهتة على ٢٢px في
/// شريط الجولة. عماد طلب أيقونة أغنى في التفاصيل، فبقت رسمة متجهة (vector):
/// جسم معدني بتدرّج، باب داخلي، قرص أرقام بعلاماته، مقبض بذراع، مفصّلين،
/// ومسامير — وكله بيتحجّم من غير ما يتبكسل، فبتفضل نضيفة في أي مقاس.
///
/// الرسمة واحدة لكل مكان في اللعبة (كارت الرصيد وشريط الجولة)، فالخزنة
/// شكلها واحد فين ما تظهر.
class PurseIcon extends StatelessWidget {
  const PurseIcon({super.key, required this.size});

  /// العرض والارتفاع. الرسمة مربعة، فرقم واحد يكفي.
  final double size;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      label: 'خزنة',
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _SafePainter(isDark: isDark)),
      ),
    );
  }
}

class _SafePainter extends CustomPainter {
  const _SafePainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.save();
    canvas.scale(s, s); // بعد كده كل الإحداثيات من ٠ لـ١.

    final steel = isDark
        ? const [Color(0xFF6B7783), Color(0xFF2B323A)]
        : const [Color(0xFFB4BEC9), Color(0xFF69737E)];
    final panel = isDark
        ? const [Color(0xFF4E5862), Color(0xFF272E36)]
        : const [Color(0xFF8E99A5), Color(0xFF4E5862)];
    final gold = isDark
        ? const [Color(0xFFFFD97A), Color(0xFFC8871B)]
        : const [Color(0xFFFFE49B), Color(0xFFB8791A)];
    final outline = isDark ? const Color(0xFF14181C) : const Color(0xFF2C333B);
    final silver = isDark
        ? const [Color(0xFFD6DEE7), Color(0xFF8A96A2)]
        : const [Color(0xFFF2F6FA), Color(0xFFA7B2BE)];

    Paint stroke(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color;

    Paint gradient(List<Color> colors, Rect rect, {bool horizontal = false}) {
      return Paint()
        ..shader = LinearGradient(
          begin: horizontal ? Alignment.centerLeft : Alignment.topCenter,
          end: horizontal ? Alignment.centerRight : Alignment.bottomCenter,
          colors: colors,
        ).createShader(rect);
    }

    // ظل تحت الخزنة.
    canvas.drawOval(
      Rect.fromLTWH(0.14, 0.90, 0.72, 0.07),
      Paint()..color = Colors.black.withValues(alpha: isDark ? 0.35 : 0.18),
    );

    // الجسم.
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0.05, 0.07, 0.90, 0.84),
      const Radius.circular(0.13),
    );
    canvas.drawRRect(body, gradient(steel, body.outerRect));
    canvas.drawRRect(body, stroke(outline, 0.042));

    // الباب الداخلي.
    final door = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0.12, 0.14, 0.76, 0.70),
      const Radius.circular(0.09),
    );
    canvas.drawRRect(door, gradient(panel, door.outerRect));
    canvas.drawRRect(door, stroke(outline.withValues(alpha: 0.7), 0.018));

    // لمعة خفيفة على النص العلوي.
    canvas.save();
    canvas.clipRRect(body);
    canvas.drawRect(
      const Rect.fromLTWH(0.08, 0.08, 0.84, 0.16),
      Paint()..color = Colors.white.withValues(alpha: isDark ? 0.05 : 0.12),
    );
    canvas.restore();

    // مفصّلين على الشمال.
    for (final top in const [0.24, 0.58]) {
      final hinge = RRect.fromRectAndRadius(
        Rect.fromLTWH(0.145, top, 0.055, 0.13),
        const Radius.circular(0.025),
      );
      canvas.drawRRect(hinge, gradient(silver, hinge.outerRect, horizontal: true));
      canvas.drawRRect(hinge, stroke(outline.withValues(alpha: 0.6), 0.012));
    }

    // قرص الأرقام.
    const dialCenter = Offset(0.40, 0.50);
    const dialRadius = 0.175;
    final dialRect = Rect.fromCircle(center: dialCenter, radius: dialRadius);
    // حلقة غامقة ورا القرص، عشان الدهبي يبان على المعدن على أي مقاس.
    canvas.drawCircle(dialCenter, dialRadius + 0.022,
        Paint()..color = outline.withValues(alpha: 0.85));
    canvas.drawCircle(dialCenter, dialRadius, gradient(gold, dialRect));
    canvas.drawCircle(dialCenter, dialRadius, stroke(outline, 0.02));
    // علامات الأرقام حوالين القرص.
    for (var i = 0; i < 12; i++) {
      final angle = i * 3.14159265 / 6;
      final from = Offset(
        dialCenter.dx + 0.135 * _cos(angle),
        dialCenter.dy + 0.135 * _sin(angle),
      );
      final to = Offset(
        dialCenter.dx + 0.160 * _cos(angle),
        dialCenter.dy + 0.160 * _sin(angle),
      );
      canvas.drawLine(
        from,
        to,
        stroke(Colors.white.withValues(alpha: 0.75), 0.010),
      );
    }
    // قلب القرص.
    canvas.drawCircle(
      dialCenter,
      dialRadius * 0.55,
      gradient(gold.reversed.toList(), dialRect),
    );
    canvas.drawCircle(
      dialCenter,
      dialRadius * 0.55,
      stroke(outline.withValues(alpha: 0.55), 0.014),
    );
    // المؤشر فوق القرص.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0.386, 0.245, 0.028, 0.055),
        const Radius.circular(0.012),
      ),
      Paint()..color = outline,
    );

    // المقبض على اليمين: ذراع معدني بقبضة.
    final arm = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0.705, 0.30, 0.075, 0.40),
      const Radius.circular(0.035),
    );
    canvas.drawRRect(arm, gradient(silver, arm.outerRect, horizontal: true));
    canvas.drawRRect(arm, stroke(outline.withValues(alpha: 0.7), 0.016));
    canvas.drawCircle(
      const Offset(0.7425, 0.50),
      0.045,
      gradient(gold, dialRect),
    );
    canvas.drawCircle(
      const Offset(0.7425, 0.50),
      0.045,
      stroke(outline.withValues(alpha: 0.6), 0.014),
    );

    // مسامير في أركان الباب.
    for (final corner in const [
      Offset(0.17, 0.19),
      Offset(0.83, 0.19),
      Offset(0.17, 0.79),
      Offset(0.83, 0.79),
    ]) {
      canvas.drawCircle(
        corner,
        0.018,
        Paint()..color = Colors.white.withValues(alpha: isDark ? 0.18 : 0.35),
      );
      canvas.drawCircle(
        corner,
        0.018,
        stroke(outline.withValues(alpha: 0.45), 0.008),
      );
    }

    // رجلين قصيرين تحت.
    for (final left in const [0.22, 0.68]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, 0.88, 0.10, 0.05),
          const Radius.circular(0.02),
        ),
        Paint()..color = outline,
      );
    }

    canvas.restore();
  }

  double _cos(double a) => _cosine(a);
  double _sin(double a) => _sine(a);

  @override
  bool shouldRepaint(covariant _SafePainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

// دوال مثلثات صغيرة بدل استيراد dart:math كله في الملف ده.
double _cosine(double a) => _Trig.cos(a);
double _sine(double a) => _Trig.sin(a);

class _Trig {
  const _Trig._();

  static double cos(double a) => _table(a, true);
  static double sin(double a) => _table(a, false);

  static double _table(double a, bool cosine) {
    // تقريب كافٍ لرسمة أيقونة.
    const steps = 24;
    final normalized = a % (2 * 3.141592653589793);
    final index = (normalized / (2 * 3.141592653589793) * steps).round() % steps;
    const values = [
      1.0, 0.9659, 0.8660, 0.7071, 0.5, 0.2588, 0.0, -0.2588, //
      -0.5, -0.7071, -0.8660, -0.9659, -1.0, -0.9659, -0.8660, -0.7071,
      -0.5, -0.2588, 0.0, 0.2588, 0.5, 0.7071, 0.8660, 0.9659,
    ];
    return cosine ? values[index] : values[(index + 6) % steps];
  }
}
