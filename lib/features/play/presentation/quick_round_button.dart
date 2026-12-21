import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';

import '../../../core/l10n/strings.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../content/domain/curriculum.dart';
import '../../content/presentation/content_pack_controller.dart';
import '../domain/play_request.dart';
import 'play_controller.dart';
import 'round_screen.dart';
import '../../../core/theme/app_theme.dart';

/// «جولة سريعة»: ten questions from one subject picked for the student.
///
/// The old game opened with this button, and it is the answer to "I don't want
/// to choose, just give me questions". The subject is random among the ones
/// that really have questions on this phone, so it never opens an empty round.
class QuickRoundButton extends ConsumerWidget {
  const QuickRoundButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(currentSessionProvider);
    final pack = ref.watch(schoolPackProvider).valueOrNull;
    final theme = Theme.of(context);
    if (session == null) return const SizedBox.shrink();

    // Every subject-term that has questions the student can actually play.
    final locked = ref.watch(settingsStoreProvider).lockedSubjects;
    final playable = pack == null
        ? const <SubjectOffering>[]
        : offeringsFor(pack, session.grade)
            .where((offering) => !offering.isComingSoon)
            .where((offering) => !locked.contains(offering.subjectId))
            .toList();

    void start() {
      final pick = playable[Random().nextInt(playable.length)];
      ref.read(playControllerProvider.notifier).start(
            PlayRequest(
              grade: pick.grade,
              subjectId: pick.subjectId,
              term: pick.term,
            ),
          );
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RoundScreen(subjectName: pick.subjectName),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: playable.isEmpty ? null : start,
        icon: const Icon(Icons.bolt_rounded, size: 22),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
        ),
        label: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              Strings.playQuickRound,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                // نص الزر الممتلئ بلونه الخاص: في الدارك الزر أغمق من
                // primary، فنص onPrimary (غامق) كان هيبقى غير مقروء.
                color: EdgeColors.of(context).onFilledButton,
              ),
            ),
            Text(
              playable.isEmpty
                  ? Strings.playQuickRoundNone
                  : Strings.playQuickRoundNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: EdgeColors.of(context)
                    .onFilledButton
                    .withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
