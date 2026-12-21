import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    this.height,
    this.fit = BoxFit.contain,
    this.showPlaceholder = false,
  });

  final Character character;
  final CharacterMood mood;
  final double size;

  /// إزاي الصورة تملأ البلوك.
  ///
  /// `contain` بيوري الصورة كلها. `cover` بيقص الجانبين: صور الشخصيات فيها
  /// فراغ شفاف كبير على اليمين والشمال (الجسم ~٣٣٪ من عرض الملف)، فلو عايز
  /// الجسم يملأ البلوك من غير فراغ حواليها، بنستعمل `cover` وندّي البلوك نسبة
  /// الجسم نفسه.
  final BoxFit fit;

  /// ارتفاع البلوك لما يكون مختلف عن العرض.
  ///
  /// الصور الكاملة (من الراس للجزمة) أطول من عرضها، فمربع ١٢٠×١٢٠ بيسيب فراغ
  /// على الجانبين. لما ندّي الصورة ارتفاعها الحقيقي (العرض = الارتفاع × نسبة
  /// الصورة) الجسم بيملأ البلوك من غير فراغ حواليه.
  final double? height;

  /// Whether a missing art file draws a placeholder box.
  ///
  /// Off in the round: a grey box above every question is noise, and a student
  /// reads it as "the app is broken". On in the characters screen, where the
  /// slot itself is the thing being looked at.
  final bool showPlaceholder;

  /// Whether the art file for this mood is really in the bundle.
  ///
  /// Checked once per path: the answer cannot change while the app runs, and
  /// loading a missing asset on every rebuild would flash the placeholder in
  /// and out.
  static final Map<String, Future<bool>> _exists = {};
  static Future<bool> _has(String path) {
    return _exists.putIfAbsent(path, () async {
      try {
        await rootBundle.load(path);
        return true;
      } catch (_) {
        return false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final animation = character.animationFor(mood);
    final art = character.artFor(mood);

    final path = animation ?? art;
    return FutureBuilder<bool>(
      future: _has(path),
      builder: (context, snapshot) {
        // Nothing at all until the bundle answers: reserving the space would
        // leave a hole above the question for every character with no art.
        if (!snapshot.hasData) return const SizedBox.shrink();
        if (snapshot.data == false) {
          return showPlaceholder
              ? SizedBox(
                  width: size,
                  height: size,
                  child: _MissingArt(size: size, name: character.name),
                )
              : const SizedBox.shrink();
        }
        return SizedBox(
          width: size,
          height: height ?? size,
          child: animation != null
              ? Lottie.asset(
                  animation,
                  fit: fit,
                  repeat: true,
                  errorBuilder: (context, error, stack) =>
                      _Still(art: art, size: size),
                )
              : _Still(art: art, size: size, fit: fit),
        );
      },
    );
  }
}

class _Still extends StatelessWidget {
  const _Still({required this.art, required this.size, this.fit = BoxFit.contain});

  final String art;
  final double size;
  final BoxFit fit;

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
        fit: fit,
        errorBuilder: (context, error, stack) =>
            _MissingArt(size: size, name: ''),
      ),
    );
  }
}

class _MissingArt extends StatelessWidget {
  const _MissingArt({required this.size, required this.name});

  final double size;
  final String name;

  @override
  Widget build(BuildContext context) {
    // A named slot with no file is a data problem, not a crash: the app keeps
    // running and the placeholder says what is missing.
    // A soft circle with the character's initial: it reads as "this one is
    // coming", not as a broken picture.
    final theme = Theme.of(context);
    return Container(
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
    );
  }
}
