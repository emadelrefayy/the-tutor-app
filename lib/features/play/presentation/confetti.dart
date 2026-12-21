import 'dart:math';

import 'package:flutter/material.dart';


/// A short burst of confetti over the end-of-round card.
///
/// It plays once and stops. A card that kept animating would keep the phone
/// awake, and a screenshot test would wait forever for it to settle. It is
/// drawn by hand instead of pulling in a package for one effect.
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({super.key, this.pieces = 40});

  final int pieces;

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..forward();

  late List<_Piece> _pieces;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // الألوان من الثيم، فمحتاجين context: بنجهّز القطع هنا مرة واحدة.
    _pieces = _makePieces(widget.pieces, Theme.of(context).colorScheme);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _ConfettiPainter(pieces: _pieces, progress: _controller.value),
          size: Size.infinite,
        ),
      ),
    );
  }

  /// The pieces are decided once, so every frame draws the same confetti
  /// falling rather than a new random set each time.
  List<_Piece> _makePieces(int count, ColorScheme scheme) {
    final random = Random(7);
    // ألوان الكونفيتي من الثيم، عشان تبان على اللايت والدارك.
    final palette = [
      scheme.primary,
      scheme.tertiary,
      scheme.secondary,
      scheme.error,
    ];
    return [
      for (var i = 0; i < count; i++)
        _Piece(
          x: random.nextDouble(),
          delay: random.nextDouble() * 0.35,
          speed: 0.6 + random.nextDouble() * 0.8,
          size: 6 + random.nextDouble() * 6,
          turn: random.nextDouble() * 6,
          color: palette[i % palette.length],
        ),
    ];
  }
}

class _Piece {
  const _Piece({
    required this.x,
    required this.delay,
    required this.speed,
    required this.size,
    required this.turn,
    required this.color,
  });

  /// Where it starts across the width, 0 to 1.
  final double x;
  final double delay;
  final double speed;
  final double size;
  final double turn;
  final Color color;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({required this.pieces, required this.progress});

  final List<_Piece> pieces;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final piece in pieces) {
      // Each piece waits its turn, then falls for the rest of the animation.
      final local = ((progress - piece.delay) / (1 - piece.delay)).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final top = -20 + local * (size.height + 40) * piece.speed;
      final left = piece.x * size.width + sin(local * 6 + piece.turn) * 18;
      paint.color = piece.color.withValues(alpha: 1 - local * 0.6);
      canvas.save();
      canvas.translate(left, top);
      canvas.rotate(local * piece.turn * 2);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: piece.size,
          height: piece.size * 0.6,
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.progress != progress;
}
