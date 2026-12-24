import 'dart:math' as math;

import 'package:flutter/material.dart';

/// أيقونات الصفحات الأربعة: الإعدادات، مدرسين اللعبة، أنت، الترتيب.
///
/// كلها عيلة واحدة: بلاطة ذهبية بحواف مدوّرة، تدرّج من فوق لتحت، لمعة رقيقة
/// على النص العلوي، وظل ناعم تحتها — والرمز نفسه أبيض دافي فوق البلاطة.
/// البلاطة والظل واللمعة مرسومين في مكان واحد ([_BadgePainter])، والرمز بس
/// هو اللي بيتغيّر، فالأربعة بيبانوا من نفس العيلة.
///
/// الرسم بالكود (vector) مش صور: بيطلع نضيف على ٢٨px في القائمة، وبيتحجّم من
/// غير بكسلة، وبيتبدّل مع الفاتح والغامق.
enum BadgeGlyph { play, settings, teachers, me, leaderboard, session }

class BadgeIcon extends StatelessWidget {
  const BadgeIcon({
    super.key,
    required this.glyph,
    this.size = 30,
    this.tint = defaultTint,
  });

  /// لون البلاطة الافتراضي (الذهبي القديم).
  static const Color defaultTint = Color(0xFFE9B646);

  final BadgeGlyph glyph;

  /// المقاس في القائمة ٢٨–٣٢، وفي الهيدر ٣٠.
  final double size;

  /// لون البلاطة. العيلة واحدة، واللون بس هو اللي بيفرّق بين الصفحات.
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _BadgePainter(glyph: glyph, isDark: isDark, tint: tint),
      ),
    );
  }
}

class _BadgePainter extends CustomPainter {
  const _BadgePainter({
    required this.glyph,
    required this.isDark,
    required this.tint,
  });

  final BadgeGlyph glyph;
  final bool isDark;
  final Color tint;

  static const Color _ink = Color(0xFFFFFBF0);
  static const Color _deepGold = Color(0xFF8A5A10);
  static const Color _holeGold = Color(0xFFD79C2A);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.save();
    canvas.scale(s, s); // كل الإحداثيات من ٠ لـ١.

    _plate(canvas);
    _glyph(canvas);

    canvas.restore();
  }

  // ------------------------------------------------------------ البلاطة ----
  void _plate(Canvas canvas) {
    const rect = Rect.fromLTWH(0.03, 0.03, 0.94, 0.94);
    final plate = RRect.fromRectAndRadius(rect, const Radius.circular(0.26));

    // ظل ناعم تحت البلاطة.
    canvas.drawRRect(
      plate.shift(const Offset(0, 0.03)),
      Paint()
        ..color = Colors.black.withValues(alpha: isDark ? 0.45 : 0.20)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.035),
    );

    // جسم البلاطة: نفس التدرّج، واللون بيتغيّر مع الصفحة.
    canvas.drawRRect(
      plate,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(tint, Colors.white, 0.55)!,
            tint,
            Color.lerp(tint, Colors.black, 0.35)!,
          ],
          stops: const [0, 0.55, 1],
        ).createShader(rect),
    );

    // حد رقيق غامق.
    canvas.drawRRect(
      plate,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.028
        ..color = Color.lerp(tint, Colors.black, 0.55)!.withValues(alpha: 0.55),
    );

    // لمعة على النص العلوي.
    canvas.save();
    canvas.clipRRect(plate);
    const shine = Rect.fromLTWH(0.03, 0.03, 0.94, 0.36);
    canvas.drawRect(
      shine,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.42),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(shine),
    );
    canvas.restore();
  }

  // ------------------------------------------------------------- الرمز ----
  void _glyph(Canvas canvas) {
    switch (glyph) {
      case BadgeGlyph.play:
        _play(canvas);
      case BadgeGlyph.settings:
        _gear(canvas);
      case BadgeGlyph.teachers:
        _cap(canvas);
      case BadgeGlyph.me:
        _person(canvas);
      case BadgeGlyph.leaderboard:
        _podium(canvas);
      case BadgeGlyph.session:
        _phones(canvas);
    }
  }

  Paint get _fill => Paint()..color = _ink;

  Paint get _softShadow => Paint()
    ..color = _deepGold.withValues(alpha: 0.45)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.014);






  /// سيشن: موبايلين بينهم إشارة (اختيار عماد ٢٤/١٢/٢٠٢٦).
  ///
  /// الإشارة قوسين مش نقطة: على ٤٨ بكسل النقطة بتختفي، والقوسين بيفضلوا
  /// مقروئين. الموبايلين عريضين شوية عن الحقيقي عشان يبانوا على الصغير.
  void _phones(Canvas canvas) {
    final stroke = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.052
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final left in <double>[0.07, 0.71]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, 0.27, 0.22, 0.46),
          const Radius.circular(0.06),
        ),
        stroke,
      );
    }
    // الإشارة بينهم: قوسين متوسّطين على نص الشكل.
    for (final radius in <double>[0.105, 0.185]) {
      canvas.drawArc(
        Rect.fromCircle(center: const Offset(0.50, 0.50), radius: radius),
        -1.05,
        2.10,
        false,
        stroke,
      );
    }
  }

  /// مثلث التشغيل، مائل شوية عشان يبان حركة مش شكل مسطّح.
  void _play(Canvas canvas) {
    final triangle = Path()
      ..moveTo(0.36, 0.26)
      ..lineTo(0.74, 0.50)
      ..lineTo(0.36, 0.74)
      ..close();
    canvas.save();
    canvas.translate(0, 0.025);
    canvas.drawPath(triangle, _softShadow);
    canvas.restore();
    canvas.drawPath(
      triangle,
      Paint()
        ..color = _ink
        ..style = PaintingStyle.fill,
    );
    // لمعة صغيرة على الحرف الشمال من المثلث.
    canvas.drawLine(
      const Offset(0.38, 0.30),
      const Offset(0.38, 0.70),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..strokeWidth = 0.02
        ..strokeCap = StrokeCap.round,
    );
  }

  void _gear(Canvas canvas) {
    const center = Offset(0.5, 0.5);

    void teeth(Paint paint, Offset shift) {
      for (var i = 0; i < 8; i++) {
        canvas.save();
        canvas.translate(center.dx + shift.dx, center.dy + shift.dy);
        canvas.rotate(i * math.pi / 4);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-0.07, -0.33, 0.14, 0.16),
            const Radius.circular(0.03),
          ),
          paint,
        );
        canvas.restore();
      }
    }

    // ظل ثم الجسم، وبعدهم القلب المفرّغ.
    teeth(_softShadow, const Offset(0, 0.025));
    canvas.drawCircle(
      center + const Offset(0, 0.025),
      0.235,
      _softShadow,
    );
    teeth(_fill, Offset.zero);
    canvas.drawCircle(center, 0.235, _fill);
    canvas.drawCircle(center, 0.095, Paint()..color = _holeGold);
    canvas.drawCircle(
      center,
      0.095,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.018
        ..color = _deepGold.withValues(alpha: 0.5),
    );
  }

  void _cap(Canvas canvas) {
    // طرطور التخرّج: مربّع مايل فوق قاعدة قصيرة.
    final cap = Path()
      ..moveTo(0.5, 0.22)
      ..lineTo(0.87, 0.39)
      ..lineTo(0.5, 0.56)
      ..lineTo(0.13, 0.39)
      ..close();
    final base = Path()
      ..moveTo(0.30, 0.45)
      ..lineTo(0.70, 0.45)
      ..lineTo(0.66, 0.66)
      ..quadraticBezierTo(0.50, 0.75, 0.34, 0.66)
      ..close();

    canvas.save();
    canvas.translate(0, 0.025);
    canvas.drawPath(cap, _softShadow);
    canvas.drawPath(base, _softShadow);
    canvas.restore();

    canvas.drawPath(cap, _fill);
    canvas.drawPath(base, _fill);

    // شرّابة على اليمين.
    canvas.drawCircle(const Offset(0.87, 0.43), 0.032, _fill);
    canvas.drawLine(
      const Offset(0.87, 0.43),
      const Offset(0.87, 0.62),
      Paint()
        ..color = _ink
        ..strokeWidth = 0.032
        ..strokeCap = StrokeCap.round,
    );
  }

  void _person(Canvas canvas) {
    final body = Path()
      ..moveTo(0.23, 0.81)
      ..lineTo(0.23, 0.70)
      ..quadraticBezierTo(0.5, 0.46, 0.77, 0.70)
      ..lineTo(0.77, 0.81)
      ..close();

    canvas.save();
    canvas.translate(0, 0.025);
    canvas.drawCircle(const Offset(0.5, 0.36), 0.15, _softShadow);
    canvas.drawPath(body, _softShadow);
    canvas.restore();

    canvas.drawCircle(const Offset(0.5, 0.36), 0.15, _fill);
    canvas.drawPath(body, _fill);
  }

  void _podium(Canvas canvas) {
    // تلات أعمدة بترتيب المنصة: (x, top, height).
    const bars = [
      (0.17, 0.50, 0.20),
      (0.41, 0.32, 0.38),
      (0.65, 0.42, 0.28),
    ];

    for (final bar in bars) {
      final path = Path()
        ..addRRect(RRect.fromRectAndRadius(
          Rect.fromLTWH(bar.$1, bar.$2, 0.18, bar.$3),
          const Radius.circular(0.045),
        ));
      canvas.save();
      canvas.translate(0, 0.025);
      canvas.drawPath(path, _softShadow);
      canvas.restore();
      canvas.drawPath(path, _fill);
    }

    // نجمة صغيرة فوق العمود الأوسط.
    final star = Path();
    const center = Offset(0.5, 0.19);
    for (var i = 0; i < 10; i++) {
      final radius = i.isEven ? 0.085 : 0.037;
      final angle = -math.pi / 2 + i * math.pi / 5;
      final point = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      if (i == 0) {
        star.moveTo(point.dx, point.dy);
      } else {
        star.lineTo(point.dx, point.dy);
      }
    }
    star.close();

    canvas.save();
    canvas.translate(0, 0.025);
    canvas.drawPath(star, _softShadow);
    canvas.restore();
    canvas.drawPath(star, _fill);
  }

  @override
  bool shouldRepaint(covariant _BadgePainter oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.isDark != isDark;
}
