import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../domain/daily_goal.dart';
import 'daily_goal_controller.dart';

/// «هدف النهاردة»: how far today's points are from the day's target.
///
/// The old game put this card at the top of the home page, and it is the thing
/// that tells a student "one more round and you're done" — so it sits above the
/// balance here too. Every number on it is the server's.
class DailyGoalCard extends ConsumerWidget {
  const DailyGoalCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goal = ref.watch(dailyGoalProvider);
    final theme = Theme.of(context);

    return goal.when(
      // A card that is still loading shows nothing rather than a zero: a zero
      // would read as "you have earned nothing today", which is a claim.
      loading: () => const SizedBox.shrink(),
      // If the function is not on the server yet (or the phone is offline), the
      // card stays away instead of showing a made-up day.
      error: (error, _) => const SizedBox.shrink(),
      data: (data) {
        if (data == null || data.goal <= 0) return const SizedBox.shrink();
        return _Body(goal: data, theme: theme);
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.goal, required this.theme});

  final DailyGoal goal;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final done = goal.done;
    // العدد المعروض أسئلة (مش نقاط)، زي ما الهدف بقى بالأسئلة.
    final shown = goal.answered > goal.goal ? goal.goal : goal.answered;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  done ? Icons.emoji_events_rounded : Icons.flag_rounded,
                  size: 22,
                  color: done ? theme.colorScheme.tertiary : theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  Strings.goalTitle,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                Text(
                  '$shown ${Strings.goalOf} ${goal.goal} ${Strings.goalUnit}',
                  style: theme.textTheme.labelLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: goal.progress,
                minHeight: 12,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation<Color>(
                  done ? theme.colorScheme.tertiary : theme.colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              done
                  ? '${Strings.goalDone} (${goal.goal} ${Strings.goalUnit})!'
                  : '${Strings.goalRemaining} ${goal.remaining} ${Strings.goalUnit}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: done ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
