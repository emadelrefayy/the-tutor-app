import 'package:flutter/material.dart';

/// The purse icon: a safe (خزنة), not the piggy bank.
///
/// It is a picture, not a Material icon, because the icon set has no safe and
/// the app's font has no emoji. The picture is drawn once and used everywhere
/// the purse shows, so the home card and the round header always match.
class PurseIcon extends StatelessWidget {
  const PurseIcon({super.key, required this.size});

  /// The width and height of the picture. The file is square, so one number
  /// is enough and the safe never comes out stretched.
  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/icon/safe.png',
      width: size,
      height: size,
      // A screen reader says what it is; the picture alone says nothing.
      semanticLabel: 'خزنة',
      filterQuality: FilterQuality.medium,
    );
  }
}
