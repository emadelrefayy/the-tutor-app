import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content/domain/subject_catalog.dart';
import '../../school/presentation/school_type_controller.dart';

import '../../../core/errors/server_error_log.dart';

import '../../../core/l10n/strings.dart';
import '../domain/character.dart';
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
            // كارت واحد بعرض الشاشة وطولها، والتنقل بين المدرسين بالسحب
            // يمين وشمال (طلب عماد ٢٤/١٢/٢٠٢٦). القائمة الرأسية القديمة كانت
            // بتعرض جزء من كارت وتخلي الصورة صغيرة.
            Expanded(
              child: PageView.builder(
                itemCount: list.length,
                itemBuilder: (context, index) {
                  final character = list[index];
                  final chosen = ref.watch(avatarProvider) == character.id;
                  return _TeacherCard(
                    character: character,
                    mood: mood,
                    chosen: chosen,
                    subjectLabel: character.subject.isEmpty
                        ? ''
                        : subjectName(character.subject,
                            ref.watch(schoolTypeProvider)),
                    onTap: () =>
                        ref.read(avatarProvider.notifier).choose(character.id),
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


/// كارت مدرّس واحد في شاشة «مدرسين اللعبة»: الشخصية كبيرة في النص على خلفية
/// بيضا، وتحت منها الاسم والمادة والوصف.
///
/// **ليه مش CharacterPortrait؟** الپانل الجانبي بيقص نص الجسم عشان الكارت
/// الأفقي القديم. في شاشة كاملة كارت بطول الشاشة، القص بيخلي الشخصية صغيرة
/// ومقطوعة، والمطلوب إنها تبان كاملة وكبيرة (طلب عماد ٢٤/١٢/٢٠٢٦).
class _TeacherCard extends StatelessWidget {
  const _TeacherCard({
    required this.character,
    required this.mood,
    required this.chosen,
    required this.subjectLabel,
    required this.onTap,
  });

  final Character character;
  final CharacterMood mood;
  final bool chosen;
  final String subjectLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: chosen
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: theme.colorScheme.primary, width: 2),
            )
          : null,
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            // خلفية الصورة بيضا في الوضعين، والصورة في النص وواخدة أكبر حجم
            // ممكن من غير قص.
            Expanded(
              flex: 5,
              child: Container(
                width: double.infinity,
                color: Colors.white,
                // Image.asset مباشرة مش CharacterView: الكارت هنا بيعرض
                // صورة ثابتة (زي الپانل في الكارت الأفقي)، وImage.asset
                // بيرسم أول لحظة بدل ما يستنى استعلام الأصول.
                child: Image.asset(
                  character.artFor(mood),
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stack) => Center(
                    child: Text(
                      character.name.characters.first,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // النص تحت الصورة: لو طال بيتزحلق بدل ما يتقطع من حرف الكارت.
            Flexible(
              flex: 3,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          character.name,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      if (chosen)
                        Text(
                          'صورتك',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                  if (subjectLabel.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _SubjectChip(label: subjectLabel),
                  ],
                  const SizedBox(height: 8),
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
            ),
          ],
        ),
      ),
    );
  }
}
