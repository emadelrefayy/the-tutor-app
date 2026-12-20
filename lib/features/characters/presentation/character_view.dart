import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../domain/character.dart';

/// Draws a character in one mood.
///
/// If the data names an animation file for the mood, that plays; otherwise the
/// still image is shown with a small built-in motion. Both paths are driven by
/// the character's data, so replacing a placeholder with real art is a file
/// swap, not a code change.
class CharacterView extends StatelessWidget {
  const CharacterView({
    super.key,
    required this.character,
    this.mood = CharacterMood.idle,
    this.size = 120,
  });

  final Character character;
  final CharacterMood mood;
  final double size;

  @override
  Widget build(BuildContext context) {
    final animation = character.animationFor(mood);
    final art = character.artFor(mood);

    return SizedBox(
      width: size,
      height: size,
      child: animation != null
          ? Lottie.asset(
              animation,
              fit: BoxFit.contain,
              repeat: true,
              errorBuilder: (context, error, stack) => _Still(art: art, size: size),
            )
          : _Still(art: art, size: size),
    );
  }
}

class _Still extends StatelessWidget {
  const _Still({required this.art, required this.size});

  final String art;
  final double size;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.96, end: 1.0),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Image.asset(
        art,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stack) => _MissingArt(size: size),
      ),
    );
  }
}

class _MissingArt extends StatelessWidget {
  const _MissingArt({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    // A named slot with no file is a data problem, not a crash: the app keeps
    // running and the placeholder says what is missing.
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(size / 6),
      ),
      child: Icon(Icons.image_outlined, size: size / 3),
    );
  }
}
