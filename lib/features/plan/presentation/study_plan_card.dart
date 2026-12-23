import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../school/presentation/school_type_controller.dart';

import '../../../core/l10n/strings.dart';
import '../domain/study_plan.dart';
import 'study_plan_controller.dart';
import 'study_plan_screen.dart';

/// كارت «جدولي» في الرئيسية: بيفكّر الطالب بحصة النهاردة، وبيفتح الجدول.
///
/// الكارت بيقرا من الجهاز بس (مفيش نت)، فبيظهر حتى لو التطبيق أوفلاين — وده
/// أهم شرط في الفيتشر: الجدول بيشتغل في أي وقت.
class StudyPlanCard extends ConsumerWidget {
  const StudyPlanCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(studyPlanProvider);
    final theme = Theme.of(context);
    final next = nextSessionToday(sessions, DateTime.now());
    final today = studyDayIndex(DateTime.now());
    final todayCount = sessionsOfDay(sessions, today).length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: theme.colorScheme.primary,
                  child: const Icon(Icons.event_note,
                      color: Colors.white, size: 26),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'جدول المذاكرة',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (sessions.isEmpty)
              Text(
                'لسه مفيش جدول. اضغط «افتح» واعمل جدولك في ٣ ضغطات.',
                style: theme.textTheme.bodyLarge,
              )
            else if (next != null)
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: Color(next.subject.color),
                    child:
                        Icon(next.subject.icon, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      next.subject.labelFor(ref.watch(schoolTypeProvider)) ==
                              ''
                          ? ''
                          : 'النهاردة: ${next.subject.labelFor(ref.watch(schoolTypeProvider))} · ${studyTimeText(next.startMinutes)}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              )
            else
              Text(
                'النهاردة مفيش مذاكرة. عندك $todayCount حصة في الجدول.',
                style: theme.textTheme.bodyLarge,
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 54)),
              onPressed: () => _open(context),
              icon: const Icon(Icons.calendar_month),
              label: const Text('جدولي', style: TextStyle(fontSize: 20)),
            ),
            const SizedBox(height: 8),
            // السطر التعريفي: بارز بلون التطبيق الأساسي، مش رمادي باهت،
            // عشان الطالب يعرف إن ده مكان عمل الجدول وإن اللعبة هتفكّره.
            Text(
              Strings.studyPlanHint,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _open(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const StudyPlanScreen()),
    );
  }
}
