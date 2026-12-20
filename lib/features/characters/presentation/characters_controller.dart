import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../domain/character.dart';

/// Characters for the picker, straight from the content pack.
final charactersProvider = FutureProvider<List<Character>>((ref) async {
  return ref.watch(characterRepositoryProvider).all();
});

/// Which mood the preview is showing. The game will drive this from play
/// events; the characters screen uses it to check that every state has art.
final characterMoodProvider = StateProvider<CharacterMood>((ref) {
  return CharacterMood.idle;
});
