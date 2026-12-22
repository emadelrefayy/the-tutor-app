import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/failure_text.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/leaderboard.dart';
import 'leaderboard_controller.dart';

/// Per-grade boards plus one clearly labelled overall board, from one call.
class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boards = ref.watch(leaderboardProvider);
    final session = ref.watch(currentSessionProvider);
    final selected = ref.watch(selectedBoardProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(Strings.boardTitle),
        actions: [
          IconButton(
            tooltip: Strings.boardRefresh,
            onPressed: () => ref.invalidate(leaderboardProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: boards.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _BoardError(message: failureText(error)),
        data: (board) {
          final entries = selected == null
              ? board.overall
              : board.boardFor(selected).entries;
          return Column(
            children: [
              _BoardPicker(
                selected: selected,
                onSelected: (grade) =>
                    ref.read(selectedBoardProvider.notifier).state = grade,
              ),
              if (selected == null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .tertiary
                        .withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    Strings.boardOverallNote,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async => ref.invalidate(leaderboardProvider),
                  child: entries.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 80),
                            Center(child: Text(Strings.boardEmpty)),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: entries.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) => _BoardRow(
                            entry: entries[index],
                            isMe:
                                entries[index].studentId == session?.studentId,
                          ),
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _BoardPicker extends StatelessWidget {
  const _BoardPicker({required this.selected, required this.onSelected});

  final int? selected;
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget chip(String label, int? value, {IconData? icon}) {
      final isSelected = selected == value;
      return Padding(
        padding: EdgeInsets.zero,
        child: ChoiceChip(
          selected: isSelected,
          onSelected: (_) => onSelected(value),
          avatar: icon == null ? null : Icon(icon, size: 18),
          label: Text(label),
          labelStyle: theme.textTheme.labelLarge?.copyWith(
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      );
    }

    // Wrapped, not a horizontal list: seven chips are wider than a phone, and a
    // list cut the first one in half, which reads as a broken row.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final grade in Leaderboard.allGrades)
            chip('${Strings.boardGrade} $grade', grade),
          chip(Strings.boardOverall, null, icon: Icons.public),
        ],
      ),
    );
  }
}

class _BoardRow extends StatelessWidget {
  const _BoardRow({required this.entry, required this.isMe});

  final LeaderboardEntry entry;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // A medal is a Material icon, not 🥇: the app's font carries no emoji, so
    // the emoji paints as an empty box on any phone without an emoji font.
    final medalColor = switch (entry.rank) {
      1 => AppTheme.medalGold,
      2 => AppTheme.medalSilver,
      3 => AppTheme.medalBronze,
      _ => null,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: isMe
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: isMe
            ? Border.all(color: theme.colorScheme.primary, width: 1.5)
            : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: medalColor == null
                ? Text(
                    '${entry.rank}',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  )
                : Icon(Icons.emoji_events_rounded, color: medalColor, size: 26),
          ),
          Expanded(
            child: Text(
              entry.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: isMe ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
          // الوحدة جنب الرصيد زي باقي الشاشات: «٤٨٠ جنيه» مش «٤٨٠» لوحده.
          Text(
            '${entry.points} ${Strings.boardUnit}',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _BoardError extends StatelessWidget {
  const _BoardError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, size: 40),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
