import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../domain/character.dart';
import 'character_view.dart';
import 'avatar_controller.dart';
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
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final character = list[index];
                  final chosen = ref.watch(avatarProvider) == character.id;
                  return Card(
                    shape: chosen
                        ? RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: theme.colorScheme.primary,
                              width: 2,
                            ),
                          )
                        : null,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => ref
                          .read(avatarProvider.notifier)
                          .choose(character.id),
                      child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CharacterView(
                            showPlaceholder: true,
                            character: character,
                            mood: mood,
                            size: 88,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    // وش الشخصية (أيقونتها) جنب اسمها.
                                    ClipOval(
                                      child: Image.asset(
                                        character.avatarPath,
                                        height: 26,
                                        width: 26,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            const SizedBox.shrink(),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        character.name,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (chosen)
                                      Padding(
                                        padding:
                                            const EdgeInsetsDirectional.only(
                                          start: 6,
                                        ),
                                        child: Text(
                                          'صورتك',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: theme.colorScheme.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    if (character.subject.isNotEmpty)
                                      _SubjectChip(
                                        label: _subjectLabel(
                                          character.subject,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  character.personality,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                    height: 1.6,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ],
                        ),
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

/// اسم المادة بالعربي جوه معرض الشخصيات.
String _subjectLabel(String key) {
  switch (key) {
    case 'arabic':
      return 'عربي';
    case 'islamic_religion':
      return 'تربية دينية';
    case 'math':
      return 'رياضيات';
    case 'english':
      return 'إنجليزي';
    case 'science':
      return 'علوم';
    case 'social_studies':
      return 'دراسات';
    case 'ict':
      return 'تكنولوجيا المعلومات';
    case 'art':
      return 'رسم';
    default:
      return '';
  }
}

/// شيب صغير باسم مادة الشخصية.
class _SubjectChip extends StatelessWidget {
  const _SubjectChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSecondaryContainer,
        ),
      ),
    );
  }
}
