import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/content_pack.dart';
import '../domain/curriculum.dart';
import 'content_pack_controller.dart';

/// The school year the student is in, and the six the game knows about.
///
/// The grade decides which questions the app downloads, so it is not something
/// the phone decides: the server returns it at login, and the teacher sets it.
/// This screen shows the student where they are, and says plainly that a wrong
/// grade is the teacher's to fix — rather than offering a switch that would put
/// a grade-four child on grade-six questions and off their own leaderboard.
class GradeScreen extends ConsumerWidget {
  const GradeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(currentSessionProvider);
    final pack = ref.watch(schoolPackProvider).valueOrNull;
    // أعداد الأسئلة لكل صف من السيرفر (ومحفوظة محليًا لو النت قطع).
    final counts = ref.watch(gradeCountsProvider).valueOrNull ?? const <int, int>{};
    final theme = Theme.of(context);
    final grade = session?.grade;

    return Scaffold(
      appBar: AppBar(title: const Text(Strings.gradeTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              Strings.gradePickNote,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            for (var number = 1; number <= 6; number++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _GradeCard(
                  number: number,
                  isMine: number == grade,
                  pack: pack,
                  serverCount: counts[number],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GradeCard extends StatelessWidget {
  const _GradeCard({
    required this.number,
    required this.isMine,
    required this.pack,
    this.serverCount,
  });

  final int number;
  final bool isMine;
  final ContentPack? pack;

  /// عدد أسئلة الصف من السيرفر. لو مش موجود، بنرجع للي على الجهاز (صف
  /// الطالب بس) بدل ما نكتب صفر.
  final int? serverCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = Strings.gradeName(number);
    // Only the student's own grade has a bank on the device: the app downloads
    // one grade, the one the student plays. So counts appear for that card only.
    final counts = isMine ? _counts(pack, number) : null;
    // عدد الأسئلة اللي على الجهاز هو رقم «محتوى البداية» قبل التحميل، فلو
    // السيرفر قال الرقم الحقيقي بنعرضه هو بس — رقمين لصف واحد بيبوّظوا الثقة.
    final hasServerCount = serverCount != null && serverCount! > 0;
    final bankLine = hasServerCount ? Strings.gradeCount(serverCount!) : null;
    final subjectsLine = isMine && hasServerCount ? _subjectCount(pack) : null;

    final background = isMine
        ? theme.colorScheme.secondaryContainer
        : theme.colorScheme.surfaceContainerHighest;
    final foreground = isMine
        ? theme.colorScheme.onSecondaryContainer
        : theme.colorScheme.onSurfaceVariant;

    return Material(
      color: background,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        // Tapping another grade explains where the grade comes from instead of
        // doing nothing at all, which reads as a broken button.
        onTap: isMine
            ? null
            : () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text(Strings.gradeLocked)),
                ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isMine ? theme.colorScheme.primary : background,
                  shape: BoxShape.circle,
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: Text(
                  '$number',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: isMine
                        ? theme.colorScheme.onPrimary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: isMine ? FontWeight.w800 : FontWeight.w400,
                        color: foreground,
                      ),
                    ),
                    if (counts != null && !hasServerCount)
                      Text(
                        counts,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: foreground),
                      ),
                    if (bankLine != null)
                      Text(
                        subjectsLine == null
                            ? bankLine
                            : '\$subjectsLine · \$bankLine',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: foreground),
                      ),
                  ],
                ),
              ),
              if (isMine)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    Strings.gradeMine,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              else
                Icon(Icons.lock_outline, size: 18, color: foreground),
            ],
          ),
        ),
      ),
    );
  }

  /// «٧ مواد» — عدد المواد اللي فيها أسئلة لصف الطالب.
  String? _subjectCount(ContentPack? pack) {
    if (pack == null) return null;
    final subjects = offeringsFor(pack, 0 + (pack.grade ?? 0))
        .where((offering) => offering.questionCount > 0)
        .length;
    if (subjects == 0) return null;
    return arabicCount(subjects, one: 'مادة واحدة', two: 'مادتين', few: 'مواد', many: 'مادة');
  }

  /// "٧ مواد · 6,232 سؤال" for the student's own grade, or null when the pack
  /// has not arrived yet — a made-up zero would read as an empty bank.
  String? _counts(ContentPack? pack, int grade) {
    if (pack == null) return null;
    final offerings = offeringsFor(pack, grade);
    final subjects = offerings
        .where((offering) => offering.questionCount > 0)
        .map((offering) => offering.subjectId)
        .toSet()
        .length;
    final questions = offerings.fold<int>(
      0,
      (total, offering) => total + offering.questionCount,
    );
    if (questions == 0) return null;
    return '$subjects ${Strings.gradeSubjects} · '
        '${_thousands(questions)} ${Strings.gradeQuestions}';
  }

  /// 6232 reads as 6,232: a five-digit number with no separator is a number a
  /// child has to count digits to understand.
  String _thousands(int value) {
    final digits = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }
}
