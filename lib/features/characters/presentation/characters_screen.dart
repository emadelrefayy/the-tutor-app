import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/server_error_log.dart';

import '../../../core/l10n/strings.dart';
import '../domain/character.dart';
import 'character_portrait.dart';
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
        // شاشة فشلت من غير زرار إعادة محاولة = طريق مسدود للطفل.
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  logServerError(error, stack: stack),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => ref.invalidate(charactersProvider),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('جرّب تاني'),
                ),
              ],
            ),
          ),
        ),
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
            // صف واحد بيتزحلق أفقيًا: الخمس تشيبات أوسع من الشاشة، والسطر
            // التاني كان بيطلع فيه شيب واحد لوحده وده شكل مكسور.
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    for (final option in CharacterMood.values)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoiceChip(
                          selected: mood == option,
                          label: Text(_moodLabel(option)),
                          visualDensity: VisualDensity.compact,
                          // مسافات أضيق: الخمس تشيبات كانوا بيزيدوا عن عرض
                          // الشاشة بـ٤٠ بكسل، فبقوا يدخلوا في صف واحد.
                          labelPadding:
                              const EdgeInsets.symmetric(horizontal: 2),
                          onSelected: (_) => ref
                              .read(characterMoodProvider.notifier)
                              .state = option,
                        ),
                      ),
                  ],
                ),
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
                    clipBehavior: Clip.antiAlias,
                    shape: chosen
                        ? RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(22),
                            side: BorderSide(
                              color: theme.colorScheme.primary,
                              width: 2,
                            ),
                          )
                        : null,
                    child: InkWell(
                      onTap: () => ref
                          .read(avatarProvider.notifier)
                          .choose(character.id),
                      // الستاك مش الصف: الصورة بتاخد طول الكارت كله من فوق
                      // لتحت، والطول بييجي من النص، والستاك هو اللي بيوصّل
                      // الطول ده للصورة.
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 156),
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final portraitWidth =
                                box.maxWidth * CharacterPortrait.widthFraction;
                            return Stack(
                              children: [
                                Padding(
                                  // الصورة واخدة اليمين، والنص على الشمال،
                                  // فبنحجز مساحة الصورة من ناحية البداية
                                  // (start = اليمين في العربي).
                                  padding: EdgeInsetsDirectional.only(
                                    start: portraitWidth,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        14, 14, 12, 14),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                character.name,
                                                style: theme
                                                    .textTheme.titleSmall
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            if (chosen)
                                              Text(
                                                'صورتك',
                                                style: theme
                                                    .textTheme.labelSmall
                                                    ?.copyWith(
                                                  color:
                                                      theme.colorScheme.primary,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                          ],
                                        ),
                                        if (character.subject.isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          _SubjectChip(
                                            label: _subjectLabel(
                                              character.subject,
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 8),
                                        Text(
                                          character.personality,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: theme
                                                .colorScheme.onSurfaceVariant,
                                            height: 1.6,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                PositionedDirectional(
                                  top: 0,
                                  bottom: 0,
                                  start: 0,
                                  width: portraitWidth,
                                  child: CharacterPortrait(
                                    character: character,
                                    mood: mood,
                                    width: portraitWidth,
                                  ),
                                ),
                              ],
                            );
                          },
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
