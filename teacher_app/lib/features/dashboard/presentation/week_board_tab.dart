import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:exam_night/core/l10n/failure_text.dart';
import 'package:exam_night/core/l10n/strings.dart';
import '../domain/week_board_row.dart';
import 'dashboard_controller.dart';

/// This week's ladder, per student, with the days they showed up.
///
/// The numbers are the server's: the same `attempts` rows the student's board
/// adds up. Nothing on this screen comes from a phone.
class WeekBoardTab extends ConsumerWidget {
  const WeekBoardTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(teacherWeekBoardProvider);

    return board.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(failureText(error)),
        ),
      ),
      data: (rows) {
        if (rows.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(Strings.dashboardWeekEmpty),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: rows.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, index) => _WeekRow(row: rows[index]),
        );
      },
    );
  }
}

class _WeekRow extends StatelessWidget {
  const _WeekRow({required this.row});

  final WeekBoardRow row;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            SizedBox(
              width: 32,
              child: Text(
                '${row.place}',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(
                    '${Strings.boardGrade} ${row.grade}، '
                    '${row.daysPlayed} ${Strings.dashboardDays}، '
                    '${Strings.dashboardCorrect} ${row.correct} '
                    '${Strings.dashboardOf} ${row.answered}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              '${row.weekPoints}',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(width: 4),
            Text(Strings.dashboardWeekPoints, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
