import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../school/domain/school_type.dart';
import '../../school/presentation/school_type_controller.dart';

import '../domain/study_plan.dart';
import 'study_plan_controller.dart';

/// الأوقات اللي الطفل بيلاقيها جاهزة، مش بيكتبها.
///
/// كتابة وقت بإيد طفل في أولى ابتدائي مش هتشتغل، فبنعرضله اختيارات كبيرة
/// وبيضغط على اللي عايزه. الأوقات مرتبة من الصبح للمساء.
const List<int> studyTimeChoices = [
  9 * 60, // ٩ ص
  10 * 60,
  11 * 60,
  12 * 60,
  14 * 60,
  15 * 60,
  15 * 60 + 30,
  16 * 60,
  16 * 60 + 30,
  17 * 60,
  17 * 60 + 30,
  18 * 60,
  18 * 60 + 30,
  19 * 60,
  19 * 60 + 30,
  20 * 60,
];

/// شاشة الجدول: النهاردة فوق، وبعدها الأسبوع كله.
///
/// كل حاجة بضغطة: الحصة بتتفتح بضغطة، وبتتمسح بضغطة، والإضافة ٣ ضغطات
/// (مادة → يوم → وقت). مفيش كتابة ولا اختيار تاريخ.
class StudyPlanScreen extends ConsumerWidget {
  const StudyPlanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(studyPlanProvider);
    final theme = Theme.of(context);
    final today = studyDayIndex(DateTime.now());

    return Scaffold(
      appBar: AppBar(title: const Text('جدولي')),
      // الزرار تحت بعرض الشاشة، مش عايم فوق المحتوى: الطفل بيلاقيه في نفس
      // المكان كل مرة، ومش بيغطي أي حصة.
      body: Column(
        children: [
          Expanded(
            child: sessions.isEmpty
                ? _EmptyPlan(theme: theme)
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    children: [
                      _DaySection(
                          day: today, title: 'النهاردة', sessions: sessions),
                      const SizedBox(height: 8),
                      for (var day = 0; day < 7; day++)
                        if (day != today &&
                            sessionsOfDay(sessions, day).isNotEmpty)
                          _DaySection(
                            day: day,
                            title: studyDayNames[day],
                            sessions: sessions,
                          ),
                    ],
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(60),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const AddStudySessionScreen()),
                ),
                icon: const Icon(Icons.add, size: 28),
                label: const Text('ضيف مذاكرة', style: TextStyle(fontSize: 22)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyPlan extends StatelessWidget {
  const _EmptyPlan({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_note, size: 96, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              'لسه مفيش جدول',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'اضغط «ضيف مذاكرة» واختار المادة واليوم والوقت. الجدول بيتحفظ على جهازك وبيشتغل من غير نت.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}

class _DaySection extends ConsumerWidget {
  const _DaySection({
    required this.day,
    required this.title,
    required this.sessions,
  });

  final int day;
  final String title;
  final List<StudySession> sessions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final daySessions = sessionsOfDay(sessions, day);
    if (daySessions.isEmpty) return const SizedBox.shrink();

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            for (final session in daySessions) _SessionRow(session: session),
          ],
        ),
      ),
    );
  }
}

class _SessionRow extends ConsumerWidget {
  const _SessionRow({required this.session});

  final StudySession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final color = Color(session.subject.color);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _openSessionSheet(context, ref, session),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.45), width: 2),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: color,
                child:
                    Icon(session.subject.icon, color: Colors.white, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.subject.labelFor(ref.watch(schoolTypeProvider)),
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${studyTimeText(session.startMinutes)} · ${session.durationMinutes} دقيقة',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.touch_app, color: color, size: 30),
            ],
          ),
        ),
      ),
    );
  }
}

void _openSessionSheet(
  BuildContext context,
  WidgetRef ref,
  StudySession session,
) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${session.subject.labelFor(ref.watch(schoolTypeProvider))} · ${studyDayNames[session.day]} · ${studyTimeText(session.startMinutes)}',
            textAlign: TextAlign.center,
            style: Theme.of(sheetContext)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 60)),
            onPressed: () {
              ref.read(studyPlanProvider.notifier).remove(session.id);
              Navigator.of(sheetContext).pop();
            },
            icon: const Icon(Icons.delete_outline),
            label: const Text('امسح الحصة', style: TextStyle(fontSize: 20)),
          ),
        ],
      ),
    ),
  );
}

/// إضافة حصة: مادة → يوم → وقت، كلها زراير كبيرة.
class AddStudySessionScreen extends ConsumerStatefulWidget {
  const AddStudySessionScreen({super.key});

  @override
  ConsumerState<AddStudySessionScreen> createState() =>
      _AddStudySessionScreenState();
}

class _AddStudySessionScreenState extends ConsumerState<AddStudySessionScreen> {
  int _step = 0;
  StudySubject? _subject;
  int? _day;
  int? _time;

  void _back() {
    if (_step == 0) {
      Navigator.of(context).pop();
    } else {
      setState(() => _step -= 1);
    }
  }

  Future<void> _save() async {
    final subject = _subject;
    final time = _time;
    if (subject == null || time == null) return;
    // «كل يوم» معناها كل أيام المدرسة (السبت للخميس) مش الجمعة.
    final days = _day == null ? [0, 1, 2, 3, 4, 5] : [_day!];
    await ref.read(studyPlanProvider.notifier).add(
          subject: subject,
          days: days,
          startMinutes: time,
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titles = ['اختار المادة', 'اختار اليوم', 'اختار الوقت'];

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: _back,
          icon: const Icon(Icons.arrow_back),
        ),
        title: Text(titles[_step]),
      ),
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(value: (_step + 1) / 3, minHeight: 6),
            Expanded(
              child: switch (_step) {
                0 => _SubjectStep(
                    school: ref.watch(schoolTypeProvider),
                    onPick: (subject) => setState(() {
                      _subject = subject;
                      _step = 1;
                    }),
                  ),
                1 => _DayStep(
                    onPick: (day) => setState(() {
                      _day = day;
                      _step = 2;
                    }),
                  ),
                _ => _TimeStep(
                    onPick: (time) => setState(() {
                      _time = time;
                      _save();
                    }),
                  ),
              },
            ),
            if (_step == 2 && _day == null)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  'هيتحفظ من السبت للخميس',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SubjectStep extends StatelessWidget {
  const _SubjectStep({required this.school, required this.onPick});

  final SchoolType? school;

  final ValueChanged<StudySubject> onPick;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      padding: const EdgeInsets.all(16),
      crossAxisCount: 2,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.25,
      children: [
        for (final subject in StudySubject.values)
          _BigTile(
            color: Color(subject.color),
            icon: subject.icon,
            label: subject.labelFor(school),
            onTap: () => onPick(subject),
          ),
      ],
    );
  }
}

class _DayStep extends StatelessWidget {
  const _DayStep({required this.onPick});

  final ValueChanged<int?> onPick;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SizedBox(
          height: 78,
          child: _BigTile(
            color: Theme.of(context).colorScheme.primary,
            icon: Icons.autorenew,
            label: 'كل يوم',
            onTap: () => onPick(null),
          ),
        ),
        const SizedBox(height: 12),
        for (var day = 0; day < 7; day++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SizedBox(
              height: 78,
              child: _BigTile(
                color: Theme.of(context).colorScheme.secondary,
                icon: Icons.event,
                label: studyDayNames[day],
                onTap: () => onPick(day),
              ),
            ),
          ),
      ],
    );
  }
}

class _TimeStep extends StatelessWidget {
  const _TimeStep({required this.onPick});

  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      padding: const EdgeInsets.all(16),
      crossAxisCount: 3,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.25,
      children: [
        for (final minutes in studyTimeChoices)
          _BigTile(
            color: Theme.of(context).colorScheme.tertiary,
            icon: Icons.schedule,
            label: studyTimeText(minutes),
            onTap: () => onPick(minutes),
          ),
      ],
    );
  }
}

/// زرار كبير: لون + أيقونة/حرف + كلمة. مقاسه مناسب لطفل ٦ سنين.
class _BigTile extends StatelessWidget {
  const _BigTile({
    required this.color,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color, width: 3),
          ),
          padding: const EdgeInsets.all(6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 30, color: color),
                const SizedBox(height: 4),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
