import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/di/providers.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../characters/presentation/student_avatar.dart';
import '../../content/presentation/content_pack_controller.dart';
import '../../play/presentation/play_controller.dart';
import '../../stats/presentation/stats_controller.dart';
import '../domain/student_report.dart';
import 'report_controller.dart';

/// تقرير الأداء: الإجمالي، كل مادة لوحدها، الدروس المحتاجة مراجعة، والتلميحات.
///
/// Every number here comes from `student_report` on the server. The phone only
/// draws them, so the report and the balance can never tell two stories.
class ReportScreen extends ConsumerWidget {
  const ReportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(studentReportProvider);

    return Scaffold(
      appBar: AppBar(title: const Text(Strings.reportTitle)),
      body: report.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => _Message(text: Strings.reportUnavailable),
        data: (data) {
          if (data == null) return _Message(text: Strings.reportUnavailable);
          if (data.isEmpty) return _Message(text: Strings.reportEmpty);
          return _ReportBody(report: data);
        },
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(text, textAlign: TextAlign.center),
      ),
    );
  }
}

class _ReportBody extends ConsumerWidget {
  const _ReportBody({required this.report});

  final StudentReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final pack = ref.watch(schoolPackProvider).valueOrNull;
    final mistakes = ref.watch(mistakeStoreProvider).read();
    // آخر حصالة وأفضل حصالة: من أرقام الجهاز، زي القديمة بالظبط.
    final stats = ref.watch(statsControllerProvider);

    String subjectName(String id) {
      for (final subject in pack?.subjects ?? const []) {
        if (subject.id == id) return subject.name;
      }
      return id;
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // اسم الطالب وصورته فوق التقرير، زي القديمة.
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: StudentAvatar(size: 52, onLight: true),
          ),
        ),
        // ------------------------------------------------ الإجمالي
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  Strings.reportOverall,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _Stat(
                        label: Strings.reportAnswered,
                        value: '${report.answered}'),
                    _Stat(
                        label: Strings.playCorrectCount,
                        value: '${report.correct}'),
                    _Stat(
                        label: Strings.playAccuracy,
                        value: '${report.accuracy}%'),
                    _Stat(
                        label: Strings.reportPoints, value: '${report.points}'),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _Stat(
                        label: Strings.reportLastRound, value: '${stats.last}'),
                    _Stat(label: Strings.playBestPurse, value: '${stats.best}'),
                    _Stat(
                        label: Strings.reportRounds, value: '${stats.rounds}'),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '${Strings.reportDays}: ${report.days} · '
                  '${Strings.reportHintsFree}: ${report.hintsFree} · '
                  '${Strings.reportHintsPaid}: ${report.hintsPaid}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // ------------------------------------------------ كل مادة
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  Strings.reportSubjects,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                for (final subject in report.subjects)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Text(subjectName(subject.subjectId),
                                style: theme.textTheme.bodyLarge),
                            const Spacer(),
                            Text(
                              '${subject.accuracy}%',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: AppTheme.seed,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: subject.accuracy / 100,
                            minHeight: 8,
                            backgroundColor:
                                theme.colorScheme.surfaceContainerHighest,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${Strings.playCorrectCount} ${subject.correct} · '
                          '${Strings.playWrongCount} ${subject.answered - subject.correct} '
                          '${Strings.playOf} ${subject.answered}',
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

        // ------------------------------------------------ دروس محتاجة مراجعة
        if (report.lessons.isNotEmpty) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    Strings.reportLessons,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  for (final lesson in report.lessons.take(8))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          const Icon(Icons.menu_book_rounded,
                              size: 16, color: AppTheme.gold),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              lesson.lesson.isEmpty
                                  ? subjectName(lesson.subjectId)
                                  : lesson.lesson,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                          Text(
                            '${lesson.wrong}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: theme.colorScheme.error,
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
        ],

        // ------------------------------------------------ الأخطاء المحفوظة
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  // الرقم ده بتاع الموبايل، مش إجمالي الغلط اللي فوق — فالعنوان
                  // بيقول كده صريح عشان الرقمين ما يتقارنوش غلط.
                  '${Strings.reportSavedMistakes}: ${mistakes.length}',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  Strings.reportMistakesNote,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: mistakes.isEmpty
                      ? null
                      : () {
                          final started = ref
                              .read(playControllerProvider.notifier)
                              .reviewMistakes();
                          if (!started) return;
                          Navigator.of(context).pop();
                        },
                  icon: const Icon(Icons.replay_rounded, size: 18),
                  label: const Text(Strings.reportTestYourself),
                ),
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: mistakes.isEmpty
                      ? null
                      : () async {
                          final sure = await showDialog<bool>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              title: const Text(Strings.reportClearMistakes),
                              content:
                                  const Text(Strings.reportClearMistakesAsk),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(false),
                                  child: const Text(Strings.cancel),
                                ),
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(true),
                                  child:
                                      const Text(Strings.reportClearMistakes),
                                ),
                              ],
                            ),
                          );
                          if (sure != true) return;
                          await ref.read(mistakeStoreProvider).clear();
                          ref.invalidate(studentReportProvider);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text(Strings.reportMistakesCleared)),
                          );
                        },
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text(Strings.reportClearMistakes),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // ------------------------------------------------ شارك مع ولي الأمر
        FilledButton.icon(
          onPressed: () => _shareWithParent(context, ref),
          icon: const Icon(Icons.share_rounded, size: 18),
          label: const Text(Strings.reportShareParent),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  /// Sends the report to a parent on WhatsApp, as plain words.
  Future<void> _shareWithParent(BuildContext context, WidgetRef ref) async {
    final text = parentReportText(report);
    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}');
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!context.mounted || opened) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text(Strings.playShareFailed)),
    );
  }
}

/// The report as a parent would read it on WhatsApp: plain numbers, no jargon.
String parentReportText(StudentReport report) {
  final lines = <String>[
    'تقرير ${Strings.appName}',
    '${Strings.reportAnswered}: ${report.answered} · '
        '${Strings.playCorrectCount}: ${report.correct} · '
        '${Strings.playAccuracy}: ${report.accuracy}%',
    '${Strings.reportPoints}: ${report.points} · ${Strings.reportDays}: ${report.days}',
  ];
  if (report.subjects.isNotEmpty) {
    lines.add(Strings.reportSubjects);
    for (final subject in report.subjects) {
      lines
          .add('· ${subject.subjectId}: ${subject.correct}/${subject.answered} '
              '(${subject.accuracy}%)');
    }
  }
  if (report.lessons.isNotEmpty) {
    lines.add(Strings.reportLessons);
    for (final lesson in report.lessons.take(5)) {
      lines.add('· ${lesson.lesson} (${lesson.wrong})');
    }
  }
  return lines.join('\n');
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          value,
          style: theme.textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w800, color: AppTheme.seed),
        ),
        Text(
          label,
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
