import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../domain/presence_snapshot.dart';
import 'presence_controller.dart';

/// "3 online right now", with the green dot the students care about.
class OnlineBadge extends ConsumerWidget {
  const OnlineBadge({super.key, this.grade});

  /// When set, only counts students in that grade.
  final int? grade;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final snapshot = ref.watch(presenceProvider).valueOrNull;
    final count = snapshot == null
        ? 0
        : (grade == null ? snapshot.count : snapshot.countForGrade(grade!));
    final live = snapshot?.source == PresenceSource.realtime;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 9,
            width: 9,
            decoration: BoxDecoration(
              color: count > 0
                  ? AppTheme.onlineGreen
                  : theme.colorScheme.outlineVariant,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count ${Strings.dashboardOnline}',
            style: theme.textTheme.labelMedium,
          ),
          if (!live && snapshot != null) ...[
            const SizedBox(width: 6),
            Icon(
              Icons.timer_outlined,
              size: 14,
              color: theme.colorScheme.outline,
            ),
          ],
        ],
      ),
    );
  }
}
