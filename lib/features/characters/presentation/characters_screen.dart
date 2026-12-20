import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../domain/character.dart';
import 'character_view.dart';
import 'characters_controller.dart';

/// Shows every character in every mood, so a missing art file is visible here
/// before a student ever sees it.
class CharactersScreen extends ConsumerWidget {
  const CharactersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final characters = ref.watch(charactersProvider);
    final mood = ref.watch(characterMoodProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text(Strings.charactersTitle)),
      body: characters.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('$error')),
        data: (list) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      Strings.charactersSubtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final option in CharacterMood.values)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        selected: mood == option,
                        label: Text(_moodLabel(option)),
                        onSelected: (_) => ref
                            .read(characterMoodProvider.notifier)
                            .state = option,
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 190,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.78,
                ),
                itemCount: list.length,
                itemBuilder: (context, index) {
                  final character = list[index];
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          Expanded(
                            child: CharacterView(
                              showPlaceholder: true,
                              character: character,
                              mood: mood,
                              size: 96,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            character.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            character.personality,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _moodLabel(CharacterMood mood) {
    switch (mood) {
      case CharacterMood.idle:
        return 'عادي';
      case CharacterMood.happy:
        return 'مبسوط';
      case CharacterMood.sad:
        return 'زعلان';
      case CharacterMood.thinking:
        return 'بيفكر';
      case CharacterMood.celebrating:
        return 'بيحتفل';
    }
  }
}
