import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/content_pack.dart';
import 'content_pack_controller.dart';

/// What content the device is holding, and how old it is. Useful while the
/// question bank is being moved onto the server.
class ContentStatusCard extends ConsumerWidget {
  const ContentStatusCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pack = ref.watch(schoolPackProvider);
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: pack.when(
          loading: () => const LinearProgressIndicator(),
          error: (error, _) => Text('$error'),
          data: (data) => _Body(pack: data, theme: theme),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.pack, required this.theme});

  final ContentPack pack;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.inventory_2_outlined, size: 20),
            const SizedBox(width: 8),
            Text('المحتوى', style: theme.textTheme.titleSmall),
            const Spacer(),
            Text(
              'v${pack.version}',
              style: theme.textTheme.labelMedium,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${pack.questions.length} سؤال، ${pack.subjects.length} مادة، '
          '${pack.characters.length} شخصية',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          pack.label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        // The starter pack is a taste, not the bank. Saying so out loud is the
        // difference between "the game is small" and "the game is broken".
        if (!pack.downloaded) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.cloud_off_rounded,
                    size: 18, color: theme.colorScheme.onErrorContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'دي نسخة محدودة جوه التطبيق. باقي الأسئلة محتاجة نت عشان تنزل.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onErrorContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
