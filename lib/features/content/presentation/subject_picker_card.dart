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

class _Body extends ConsumerWidget {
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

  /// Opens a round for one subject and term.
  void _startRound(
    BuildContext context,
    WidgetRef ref,
    SubjectOffering offering,
  ) {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final offerings = offeringsFor(pack, grade);
    // One row per subject, one button per term.
    final subjects = <String, List<SubjectOffering>>{};
    for (final offering in offerings) {
      subjects.putIfAbsent(offering.subjectId, () => []).add(offering);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${Strings.offeringsTitle} ${Strings.gradeName(grade)}',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          switch (sync) {
            OfferingSync.synced => Strings.offeringsHint,
            OfferingSync.checking => Strings.offeringsChecking,
            OfferingSync.offline => Strings.offeringsOffline,
          },
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        for (final entry in subjects.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      subjectIcon(entry.key),
                      size: 20,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    // A long name ("تكنولوجيا المعلومات") wraps instead of
                    // pushing the row past the card on a narrow phone.
                    Flexible(
                      child: Text(
                        entry.value.first.subjectName,
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                  ],
                ),
                if (languageSchool && pack.isArabicStandIn(entry.key, grade))
                  Text(
                    Strings.offeringsLanguageStandIn,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: 4),
                // One button per term, and they wrap on a narrow phone instead
                // of pushing the subject name off the card.
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final offering in entry.value)
                      _TermButton(
                        offering: offering,
                        sync: sync,
                        onTap: offering.isComingSoon
                            ? null
                            : () => _startRound(context, ref, offering),
                      ),
                  ],
                ),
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

/// One term of one subject: a button that starts the round, or a quiet label
/// saying why it cannot start yet.
class _TermButton extends StatelessWidget {
  const _TermButton({
    required this.offering,
    required this.sync,
    required this.onTap,
  });

  final SubjectOffering offering;
  final OfferingSync sync;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final term = offering.term == 1 ? Strings.termOne : Strings.termTwo;
    final coming = offering.isComingSoon;
    // An empty subject says "قريبًا" only once we know the device holds the
    // whole bank; before that it is still downloading, or we cannot tell.
    final emptyLabel = switch (sync) {
      OfferingSync.synced => Strings.comingSoon,
      OfferingSync.checking => Strings.downloading,
      OfferingSync.offline => Strings.notOnDevice,
    };
    final background = coming
        ? theme.colorScheme.surfaceContainerHighest
        : theme.colorScheme.secondaryContainer;
    final foreground = coming
        ? theme.colorScheme.onSurfaceVariant
        : theme.colorScheme.onSecondaryContainer;

    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(term,
            style: theme.textTheme.labelMedium?.copyWith(color: foreground)),
        const SizedBox(width: 6),
        Text(
          coming ? emptyLabel : '${offering.questionCount}',
          style: theme.textTheme.labelMedium?.copyWith(
            color: foreground,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (!coming) ...[
          const SizedBox(width: 4),
          Icon(Icons.play_arrow_rounded, size: 16, color: foreground),
        ],
      ],
    );

    return Material(
      color: background,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: label,
        ),
      ),
    );
  }
}
