import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/l10n/strings.dart';
import '../../play/presentation/play_controller.dart';
import '../../play/presentation/play_view.dart';
import '../data/daily_store.dart';

/// «تحدي اليوم»: سؤال من كل مادة، ونتيجة اليوم محفوظة على الموبايل.
///
/// The old game put this card on the home page with the day's best result next
/// to it. The questions and the scoring are the same as any round: the server
/// judges every answer.
class DailyChallengeCard extends ConsumerWidget {
  const DailyChallengeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final record =
        ref.watch(dailyStoreProvider).forDay(dayKeyFor(DateTime.now()));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  height: 52,
                  width: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.tertiary.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.today_rounded, color: theme.colorScheme.tertiary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        Strings.dailyTitle,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        record == null
                            ? Strings.dailyNote
                            : '${Strings.dailyBest}: ${record.best} · '
                                '${Strings.dailyPlays}: ${record.plays}',
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () {
                final started =
                    ref.read(playControllerProvider.notifier).startDaily();
                if (!started) {
                  // بدل الزرار الميت: الطالب يعرف ليه مفيش حاجة فتحت.
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text(Strings.dailyEmpty)),
                  );
                  return;
                }
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const DailyChallengeScreen(),
                  ),
                );
              },
              child: const Text(Strings.dailyPlay),
            ),
          ],
        ),
      ),
    );
  }
}

/// The page the challenge plays on: the same round screen, titled.
class DailyChallengeScreen extends ConsumerWidget {
  const DailyChallengeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text(Strings.dailyTitle)),
      body: const SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: PlayView(),
      ),
    );
  }
}
