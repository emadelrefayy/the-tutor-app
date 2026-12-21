import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../content/presentation/content_pack_controller.dart';
import '../domain/character.dart';
import 'character_view.dart';
import 'characters_controller.dart';
import 'characters_screen.dart';

/// كارت الشخصيات في الرئيسية: الشخصيات واقفة، كل واحدة باسمها ومادتها.
///
/// The old game showed the four characters standing on its home page. The art
/// is data (a file per mood); until a file is dropped in, the card shows the
/// name and the subject instead of a broken picture.
class CharactersStripCard extends ConsumerWidget {
  const CharactersStripCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final characters = ref.watch(charactersProvider).valueOrNull ?? const [];
    // أسماء المواد بالعربي من البنك. «general» مش اسم مادة، فمابنعرضهاش.
    final subjects =
        ref.watch(schoolPackProvider).valueOrNull?.subjects ?? const [];
    String subjectName(String id) {
      for (final subject in subjects) {
        if (subject.id == id) return subject.name;
      }
      return '';
    }

    if (characters.isEmpty) return const SizedBox.shrink();

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const CharactersScreen()),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    Strings.charactersTitle,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const Spacer(),
                  const Icon(Icons.chevron_right, size: 20),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final character in characters.take(4))
                    Expanded(
                      child: Column(
                        children: [
                          CharacterView(
                            character: character,
                            mood: CharacterMood.idle,
                            size: 64,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            character.name,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          if (subjectName(character.subject).isNotEmpty)
                            Text(
                              subjectName(character.subject),
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
