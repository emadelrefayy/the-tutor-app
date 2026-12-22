import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/l10n/strings.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../play/domain/play_request.dart';
import '../../play/presentation/play_controller.dart';
import '../../play/presentation/round_screen.dart';
import '../../school/domain/school_type.dart';
import '../../school/presentation/school_type_controller.dart';
import '../domain/content_pack.dart';
import '../domain/curriculum.dart';
import 'content_pack_controller.dart';

/// What the device knows about the server's pack when the card is drawn.
enum OfferingSync {
  /// The version check came back, so an empty subject really has no bank yet.
  synced,

  /// The check is still running: a zero may just not be downloaded yet.
  checking,

  /// The check failed, so a zero proves nothing.
  offline,
}

/// The subjects of the student's grade, and the way into a round.
///
/// This is the game's front door: the student taps a subject and a term, and
/// the round opens on questions from that subject only. A subject with no
/// questions yet says "قريبًا" instead of vanishing, so a missing bank reads as
/// a plan, not as a bug — and the day its file is loaded the pill turns into a
/// button with no code change.
class SubjectPickerCard extends ConsumerWidget {
  const SubjectPickerCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(currentSessionProvider);
    final pack = ref.watch(schoolPackProvider);
    // Whether the device holds everything the server has. Until that check
    // comes back, a subject with no questions here may simply not be
    // downloaded yet, and saying "قريبًا" then would be a lie about the bank.
    final refresh = ref.watch(contentRefreshProvider);
    final theme = Theme.of(context);
    final grade = session?.grade;
    if (grade == null) return const SizedBox.shrink();
    final languageSchool = ref.watch(schoolTypeProvider) == SchoolType.language;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: pack.when(
          loading: () => const LinearProgressIndicator(),
          // A failed download is not the student's fault and not something a
          // raw exception should explain. The common case is a grade that
          // changed on the server after this phone signed in, and the fix for
          // that is to sign in again.
          error: (error, _) => _PackError(error: error),
          data: (data) => _Body(
            pack: data,
            grade: grade,
            theme: theme,
            languageSchool: languageSchool,
            sync: refresh.isLoading
                ? OfferingSync.checking
                : refresh.hasError
                    ? OfferingSync.offline
                    : OfferingSync.synced,
          ),
        ),
      ),
    );
  }
}

/// What the card says when the pack could not be fetched.
class _PackError extends ConsumerWidget {
  const _PackError({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final failure =
        error is AppFailure ? error as AppFailure : AppFailure.fromServer(error);
    final gradeChanged = failure.code == FailureCode.notAllowed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          gradeChanged ? Strings.packGradeChanged : Strings.packDownloadFailed,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () {
            // Ask again from scratch: the cached failure is not an answer.
            ref.invalidate(contentPackProvider);
            ref.invalidate(contentRefreshProvider);
          },
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text(Strings.packRetry),
        ),
      ],
    );
  }
}

/// مواد الصف، مقسومة على ترمين: زرارين كبار فوق، وواحد بس شغّال في المرة.
///
/// الترم الأول والترم الثاني مش جنب بعض على نفس السطر (كان بيبقى زرارين صغيرين
/// جنب اسم المادة، والطالب بيضغط الغلط). دلوقتي الطالب بيختار الترم الأول
/// الأول، وبعدها بتظهر مواد الترم ده لوحدها، وكل مادة ليها زرار واحد بيبدأ
/// الجولة. الاختيار محفوظ في الشاشة نفسها (مش على السيرفر) لأن ده اختيار
/// عرض مش جزء من الحساب.
class _Body extends ConsumerStatefulWidget {
  const _Body({
    required this.pack,
    required this.grade,
    required this.theme,
    required this.sync,
    required this.languageSchool,
  });

  final ContentPack pack;
  final int grade;
  final ThemeData theme;
  final OfferingSync sync;

  /// True for a language school: maths and science are meant to be in English,
  /// and the card says so where the English bank has not arrived yet.
  final bool languageSchool;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  /// الترم المفتوح دلوقتي. الأول هو الافتراضي لأن معظم الأسئلة فيه.
  int _term = 1;

  /// Opens a round for one subject and term.
  void _startRound(SubjectOffering offering) {
    ref.read(playControllerProvider.notifier).start(
          PlayRequest(
            grade: offering.grade,
            subjectId: offering.subjectId,
            term: offering.term,
          ),
        );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RoundScreen(subjectName: offering.subjectName),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final offerings = offeringsFor(widget.pack, widget.grade);

    // عدد أسئلة كل ترم على الزرار، عشان الطالب يشوف قبل ما يضغط.
    int countOf(int term) => offerings
        .where((offering) => offering.term == term)
        .fold(0, (sum, offering) => sum + offering.questionCount);

    // مواد الترم المختار بس، بترتيب المنهج، ومادة واحدة لكل صف.
    final subjects = <String, SubjectOffering>{};
    for (final offering in offerings) {
      if (offering.term != _term) continue;
      subjects.putIfAbsent(offering.subjectId, () => offering);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${Strings.offeringsTitle} ${Strings.gradeName(widget.grade)}',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          switch (widget.sync) {
            OfferingSync.synced => Strings.offeringsTermHint,
            OfferingSync.checking => Strings.offeringsChecking,
            OfferingSync.offline => Strings.offeringsOffline,
          },
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _TermSwitch(
                label: Strings.termOne,
                questionCount: countOf(1),
                selected: _term == 1,
                onTap: () => setState(() => _term = 1),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _TermSwitch(
                label: Strings.termTwo,
                questionCount: countOf(2),
                selected: _term == 2,
                onTap: () => setState(() => _term = 2),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (subjects.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              Strings.comingSoon,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          )
        else
          for (final offering in subjects.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _SubjectRow(
                offering: offering,
                sync: widget.sync,
                languageStandIn: widget.languageSchool &&
                    widget.pack.isArabicStandIn(
                        offering.subjectId, widget.grade),
                onTap: offering.isComingSoon
                    ? null
                    : () => _startRound(offering),
              ),
            ),
      ],
    );
  }
}

/// زرار ترم واحد: كبير، وواضح إنه مختار أو لأ.
class _TermSwitch extends StatelessWidget {
  const _TermSwitch({
    required this.label,
    required this.questionCount,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int questionCount;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final background = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.surfaceContainerHighest;
    final foreground = selected
        ? theme.colorScheme.onPrimary
        : theme.colorScheme.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Column(
              children: [
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$questionCount ${Strings.offeringsTermQuestions}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: foreground,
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

/// مادة واحدة في الترم المفتوح: الاسم، وزرار واحد بيبدأ الجولة.
///
/// مادة بنك أسئلتها لسه ما نزلش بتقول «قريبًا» (أو «بيتنزّل»/«مش على الموبايل»
/// حسب حالة السيرفر) ومالهاش زرار، فمفيش ضغطة بتودّي على جولة فاضية.
class _SubjectRow extends StatelessWidget {
  const _SubjectRow({
    required this.offering,
    required this.sync,
    required this.languageStandIn,
    required this.onTap,
  });

  final SubjectOffering offering;
  final OfferingSync sync;
  final bool languageStandIn;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final coming = offering.isComingSoon;
    final emptyLabel = switch (sync) {
      OfferingSync.synced => Strings.comingSoon,
      OfferingSync.checking => Strings.downloading,
      OfferingSync.offline => Strings.notOnDevice,
    };

    return Row(
      children: [
        Icon(
          subjectIcon(offering.subjectId),
          size: 20,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        // اسم طويل («تكنولوجيا المعلومات») بيلف بدل ما يزق الزرار برة الكارت.
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(offering.subjectName, style: theme.textTheme.bodyLarge),
              if (languageStandIn)
                Text(
                  Strings.offeringsLanguageStandIn,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (coming)
          Text(
            emptyLabel,
            style: theme.textTheme.labelMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          )
        else
          FilledButton.tonal(
            onPressed: onTap,
            // الثيم بيعمل أزرار بعرض الشاشة (minimumSize بعرض لانهائي)، والزرار
            // ده جوه صف جنب اسم المادة، فبنسيبه على مقاسه الطبيعي.
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(Strings.offeringsStart),
                const SizedBox(width: 4),
                Text(
                  '${offering.questionCount}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(Icons.play_arrow_rounded, size: 16),
              ],
            ),
          ),
      ],
    );
  }
}

/// The picture each subject wears, the way the old game's grid did.
///
/// Icons, never emoji or letters: the app's font has no emoji, so a character
/// that is missing from it paints as an empty box on a phone.
IconData subjectIcon(String subjectId) => switch (subjectId) {
      'arabic' => Icons.menu_book_rounded,
      'islamic_religion' => Icons.auto_stories_rounded,
      'math' => Icons.calculate_rounded,
      'english' => Icons.translate_rounded,
      'science' => Icons.science_rounded,
      'social_studies' => Icons.public_rounded,
      'ict' => Icons.computer_rounded,
      'art' => Icons.palette_rounded,
      _ => Icons.book_rounded,
    };
