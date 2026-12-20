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
    final pack = ref.watch(contentPackProvider);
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
      ],
    );
  }
}
