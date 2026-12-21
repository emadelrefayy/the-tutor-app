import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/l10n/strings.dart';
import '../domain/character.dart';
import 'character_view.dart';

/// تقديم الشخصية أول مرة: بيتكلم مع الطالب مرة واحدة، ويفضل مفتوح بعدها.
///
/// The old game introduced each character once and then unlocked them. Which
/// characters are introduced is kept on the phone, and the unlock rule is
/// simple and honest: a character is introduced the first time it shows up in a
/// round the student is playing. The bank's characters all carry
/// `subject: general` today, so a per-subject unlock rule would have nothing to
/// stand on — that changes when the data does.
class CharacterIntro {
  CharacterIntro(this._store);

  final dynamic _store;

  static const String key = 'character_intro_v1';

  Set<String> get seen {
    final raw = _store.readMap(key)?['seen'];
    if (raw is! List) return {};
    return {
      for (final id in raw)
        if (id is String) id
    };
  }

  Future<void> markSeen(String id) async {
    final all = seen..add(id);
    await _store.writeMap(key, {'seen': all.toList()});
  }
}

/// Shows the one-time introduction for a character, if it was never shown.
Future<void> maybeIntroduceCharacter(
  BuildContext context,
  WidgetRef ref,
  Character character,
) async {
  final intro = ref.read(characterIntroProvider);
  if (intro.seen.contains(character.id)) return;
  await intro.markSeen(character.id);
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('${Strings.characterIntroTitle} ${character.name}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CharacterView(
            character: character,
            mood: CharacterMood.idle,
            size: 110,
            showPlaceholder: true,
          ),
          const SizedBox(height: 12),
          Text(
            character.personality.isEmpty
                ? Strings.characterIntroBody
                : character.personality,
            textAlign: TextAlign.center,
          ),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text(Strings.characterIntroOk),
        ),
      ],
    ),
  );
}
