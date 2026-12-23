import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../characters/presentation/student_avatar.dart';
import '../domain/honour_entry.dart';
import 'honour_controller.dart';

/// كارت التكريم في الرئيسية.
///
/// المدرّس بيكتب التكريم في الداشبورد، والكارت ده أول مكان بيظهر فيه جوه
/// اللعبة. لو مفيش تكريم ساري، الكارت مش موجود خالص — مفيش مكان فاضي.
class HonourCard extends ConsumerWidget {
  const HonourCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final honour = ref.watch(honourForCardProvider).valueOrNull;
    if (honour == null || honour.isEmpty) return const SizedBox.shrink();

    final mine = honour.mine;
    final gold = AppTheme.brandGold(theme.brightness);

    return Card(
      color: gold.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.workspace_premium_rounded, size: 22, color: gold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    Strings.honourTitle,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            if (mine != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  const StudentAvatar(size: 44),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          Strings.honourYouAreIt,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          mine.achievement,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (mine.photoStatus == 'pending') ...[
                const SizedBox(height: 8),
                Text(
                  Strings.honourPhotoPending,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (mine.expiresAt != null) ...[
                const SizedBox(height: 6),
                Text(
                  Strings.honourUntil(_date(mine.expiresAt!)),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ] else ...[
              const SizedBox(height: 8),
              Text(
                Strings.honourClassmates,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              for (final entry in honour.classmates) _Row(entry: entry),
            ],
          ],
        ),
      ),
    );
  }

  static String _date(DateTime value) {
    final local = value.toLocal();
    return '${local.day}/${local.month}';
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.entry});

  final HonourEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.star_rounded,
              size: 16, color: AppTheme.brandGold(theme.brightness)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '${entry.displayName} — ${entry.achievement}',
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
