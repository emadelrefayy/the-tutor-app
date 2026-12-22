import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'share_game_card.dart';

import '../../../core/config/app_config.dart';
import '../../../core/l10n/strings.dart';
import '../../content/presentation/content_pack_controller.dart';

/// «عن اللعبة»: الهدف، المصادر، طريقة الحساب، والمحتوى اللي جوه النسخة.
///
/// كانت نافذة صغيرة فيها سطرين. عماد طلب تفاصيل أكتر، فبقت شاشة كاملة —
/// وكل رقم فيها بيتقري من الباكدج اللي على الموبايل، مش مكتوب بالإيد.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final pack = ref.watch(schoolPackProvider).valueOrNull;
    final questions = pack?.questions.length ?? 0;
    final subjects = pack?.subjects ?? const [];

    return Scaffold(
      appBar: AppBar(title: const Text(Strings.settingsAbout)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const ShareGameCard(),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: theme.colorScheme.primaryContainer,
                    child: Icon(
                      Icons.auto_stories_rounded,
                      size: 30,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          Strings.appName,
                          style: theme.textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          // الأرقام والـ+ بتتقلب في العربي، فبنعزلها LTR.
                          '${Strings.aboutVersionTitle} \u2066${AppConfig.appVersion}\u2069',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _Section(
            icon: Icons.flag_rounded,
            title: Strings.aboutGoalTitle,
            body: Strings.aboutGoalBody,
          ),
          _Section(
            icon: Icons.menu_book_rounded,
            title: Strings.aboutSourcesTitle,
            body: Strings.aboutSourcesBody,
          ),
          _Section(
            icon: Icons.calculate_rounded,
            title: Strings.aboutHowTitle,
            body: Strings.aboutHowBody,
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.library_books_rounded,
                          size: 20, color: theme.colorScheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        Strings.aboutContentTitle,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '$questions ${Strings.aboutContentQuestions} · ${Strings.aboutContentGrades}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (subjects.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final subject in subjects)
                          Chip(
                            label: Text(subject.name),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    Strings.settingsAboutBody,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// قسم بعنوان وأيقونة ونص طويل.
class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(body, style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
