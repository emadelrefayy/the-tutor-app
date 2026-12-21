import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../content/domain/content_pack.dart';
import '../domain/ladder_state.dart';
import 'ladder_controller.dart';

/// «السلم»: eleven levels, one mistake ends it, 500 at the top.
///
/// Every rule on this screen comes from the server's `start_ladder`, and the
/// only money on it comes from `ladder_top`. A run that stops earns nothing —
/// the screen says so in words, because "0" with no explanation reads as a bug.
class LadderScreen extends ConsumerStatefulWidget {
  const LadderScreen({super.key});

  @override
  ConsumerState<LadderScreen> createState() => _LadderScreenState();
}

class _LadderScreenState extends ConsumerState<LadderScreen> {
  bool _starting = false;
  LadderStart? _lastFailure;

  @override
  Widget build(BuildContext context) {
    final run = ref.watch(ladderControllerProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text(Strings.ladderTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: run == null
              ? _Intro(
                  starting: _starting,
                  failure: _lastFailure,
                  onStart: _start,
                )
              : _Run(run: run, theme: theme),
        ),
      ),
    );
  }

  Future<void> _start() async {
    setState(() {
      _starting = true;
      _lastFailure = null;
    });
    final result = await ref.read(ladderControllerProvider.notifier).start();
    if (!mounted) return;
    setState(() {
      _starting = false;
      _lastFailure = result == LadderStart.started ? null : result;
    });
  }
}

/// What the ladder is, before the student starts climbing.
class _Intro extends StatelessWidget {
  const _Intro({
    required this.starting,
    required this.failure,
    required this.onStart,
  });

  final bool starting;
  final LadderStart? failure;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.stairs_rounded, size: 26, color: theme.colorScheme.tertiary),
                const SizedBox(width: 8),
                Text(
                  Strings.ladderTitle,
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(Strings.ladderRules, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: starting ? null : onStart,
              child: starting
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text(Strings.ladderStart),
            ),
            if (failure != null) ...[
              const SizedBox(height: 10),
              Text(
                switch (failure!) {
                  LadderStart.notEnoughQuestions => Strings.ladderNeedsBank,
                  LadderStart.noPack => Strings.ladderNeedsBank,
                  _ => Strings.ladderUnavailable,
                },
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One run: the dots, the level, the question, and the two hints.
class _Run extends ConsumerWidget {
  const _Run({required this.run, required this.theme});

  final LadderState run;
  final ThemeData theme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (run.status == LadderStatus.topped) {
      return _End(
        title: Strings.ladderTopped,
        note: '${Strings.ladderPoints} ${run.points}  +  '
            '${Strings.ladderBonus} ${run.bonus}',
        good: true,
      );
    }
    if (run.status == LadderStatus.failed) {
      return const _End(
        title: Strings.ladderFailed,
        note: Strings.ladderFailedNote,
        good: false,
      );
    }

    final question = run.current;
    if (question == null) return const SizedBox.shrink();
    final controller = ref.read(ladderControllerProvider.notifier);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Dots(run: run),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  '${Strings.ladderLevel} ${run.level} ${Strings.playOf} ${run.total}',
                  style: theme.textTheme.labelLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                Text(
                  '${Strings.ladderHints} ${run.hintsLeft}',
                  style: theme.textTheme.labelLarge,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              question.prompt,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            for (var option = 0; option < question.options.length; option++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _Option(
                  label: question.options[option],
                  state: _stateFor(question, option, run),
                  onTap: run.isAnswered || option == run.eliminated
                      ? null
                      : () => controller.answer(option),
                ),
              ),
            const SizedBox(height: 6),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: run.isAnswered || run.hintsLeft <= 0
                      ? null
                      : controller.useHint,
                  icon: const Icon(Icons.lightbulb_outline, size: 18),
                  label: const Text(Strings.playHint),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: run.isAnswered ? null : controller.skip,
                  icon: const Icon(Icons.skip_next_rounded, size: 18),
                  label: const Text(Strings.ladderSkip),
                ),
              ],
            ),
            if (run.isAnswered && run.isRunning) ...[
              const SizedBox(height: 12),
              Text(
                Strings.playCorrect,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: controller.next,
                child: Text(
                  run.level >= run.total ? Strings.ladderTop : Strings.playNext,
                ),
              ),
            ],
            if (run.submitting) ...[
              const SizedBox(height: 10),
              const LinearProgressIndicator(),
            ],
          ],
        ),
      ),
    );
  }

  _OptionState _stateFor(Question question, int option, LadderState run) {
    if (!run.isAnswered && option == run.eliminated) return _OptionState.out;
    if (!run.isAnswered) return _OptionState.idle;
    if (option == question.correctIndex) return _OptionState.right;
    if (option == run.selected) return _OptionState.wrong;
    return _OptionState.idle;
  }
}

enum _OptionState { idle, right, wrong, out }

class _Option extends StatelessWidget {
  const _Option({required this.label, required this.state, required this.onTap});

  final String label;
  final _OptionState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Color background;
    final Color border;
    switch (state) {
      case _OptionState.right:
        background = theme.colorScheme.primary.withValues(alpha: 0.14);
        border = theme.colorScheme.primary;
      case _OptionState.wrong:
        background = theme.colorScheme.errorContainer;
        border = theme.colorScheme.error;
      case _OptionState.out:
        background = theme.colorScheme.surfaceContainerHighest;
        border = theme.colorScheme.outlineVariant;
      case _OptionState.idle:
        background = theme.colorScheme.surface;
        border = theme.colorScheme.outlineVariant;
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border),
        ),
        child: Text(
          label,
          style: state == _OptionState.out
              ? theme.textTheme.bodyLarge?.copyWith(
                  decoration: TextDecoration.lineThrough,
                  color: theme.colorScheme.onSurfaceVariant,
                )
              : theme.textTheme.bodyLarge,
        ),
      ),
    );
  }
}

/// Eleven dots: the levels already climbed and the one being climbed.
class _Dots extends StatelessWidget {
  const _Dots({required this.run});

  final LadderState run;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var level = 1; level <= run.total; level++)
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: level < run.level
                  ? theme.colorScheme.tertiary
                  : level == run.level
                      ? theme.colorScheme.primary
                      : theme.colorScheme.surfaceContainerHighest,
            ),
          ),
      ],
    );
  }
}

/// The end of a run: the top, or the moment it stopped.
class _End extends ConsumerWidget {
  const _End({required this.title, required this.note, required this.good});

  final String title;
  final String note;
  final bool good;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              good ? Icons.emoji_events_rounded : Icons.flag_circle_rounded,
              size: 56,
              color: good ? theme.colorScheme.tertiary : theme.colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(note, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => ref.read(ladderControllerProvider.notifier).reset(),
              child: const Text(Strings.ladderAgain),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: const Text(Strings.playOtherSubject),
            ),
          ],
        ),
      ),
    );
  }
}
