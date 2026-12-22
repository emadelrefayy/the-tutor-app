import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../balance/presentation/balance_controller.dart';
import '../../balance/presentation/purse_icon.dart';
import '../../characters/domain/character.dart';
import '../../characters/presentation/character_intro.dart';
import '../../characters/presentation/character_view.dart';
import '../../characters/presentation/student_avatar.dart';
import '../../content/domain/content_pack.dart';
import '../../../core/di/providers.dart';
import '../../content/presentation/content_pack_controller.dart';
import '../domain/round_state.dart';
import 'confetti.dart';
import 'play_controller.dart';
import '../../../core/l10n/bidi_text.dart';

/// One practice round with the character reacting to each answer.
class PlayView extends ConsumerWidget {
  const PlayView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pack = ref.watch(schoolPackProvider);
    final round = ref.watch(playControllerProvider);

    // A round is built when the student picks a subject. If the pack was still
    // loading at that moment, it is built here instead of showing an empty
    // round that looks broken.
    pack.whenData((data) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(playControllerProvider.notifier).ensureStarted(data);
      });
    });

    if (pack.isLoading) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: LinearProgressIndicator(),
        ),
      );
    }

    if (round == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(Strings.playPickSubject),
        ),
      );
    }

    if (round.questions.isEmpty) {
      // A grade whose bank has not arrived yet. Saying so is kinder than an
      // empty round that looks broken.
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                Strings.playNoContentForGrade,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                Strings.playNoContentForGradeNote,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      );
    }

    if (round.isFinished) {
      return _FinishedCard(round: round);
    }

    return _QuestionCard(key: ValueKey(round.current!.id), round: round);
  }
}

class _QuestionCard extends ConsumerWidget {
  const _QuestionCard({super.key, required this.round});

  final RoundState round;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final question = round.current!;
    final character = ref.watch(roundCharacterProvider).valueOrNull;
    final mood = moodForRound(round);
    // Only the terms that hold questions for this grade are offered: a term
    // with nothing in it would open an empty round.
    final terms = ref.read(playControllerProvider.notifier).termsForRequest();
    // الحصالة من السيرفر، مش مجموع على الموبايل.
    final purse = ref.watch(balanceControllerProvider)?.balance;
    // أول مرة الشخصية تظهر للطالب، بتقدم نفسها مرة واحدة.
    if (character != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        maybeIntroduceCharacter(context, ref, character);
      });
    }
    // التلميح التاني بيتقفل لو الحصالة أقل من تمنه، زي اللعبة القديمة.
    final hintBlocked = round.hints.length == 1 &&
        purse != null &&
        purse < PlayController.hintCost;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        // لما السؤال قصير (صح/خطأ أو اختيار ببديلين) الكارت بيطول مع الشاشة،
        // فالمحتوى بيتوزّع على طولها بدل ما يتكدس فوق ويسيب فراغ تحت.
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (terms.length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SegmentedButton<int>(
                  segments: [
                    for (final term in terms)
                      ButtonSegment<int>(
                        value: term,
                        label: Text(_termLabel(term)),
                      ),
                  ],
                  selected: {round.term},
                  showSelectedIcon: false,
                  onSelectionChanged: (selection) => ref
                      .read(playControllerProvider.notifier)
                      .switchTerm(selection.first),
                ),
              ),
            // اسم الوضع والحصالة فوق، زي اللعبة القديمة: الطالب عارف هو في
            // أنهي وضع، وقافل كام في حصالته وهو جوه الجولة.
            Row(
              children: [
                Text(
                  _modeLabel(round.mode),
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const Spacer(),
                if (purse != null)
                  _Chip(
                    leading: const PurseIcon(size: 22),
                    label: '$purse',
                    color: theme.colorScheme.tertiary,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  '${Strings.playQuestionOf} ${round.index + 1} ${Strings.playOf} ${round.questions.length}',
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(width: 8),
                _Chip(
                  label: _difficultyLabel(question.difficulty),
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const Spacer(),
                if (round.streak > 1)
                  _Chip(
                    leading: Icon(
                      Icons.local_fire_department_rounded,
                      size: 15,
                      color: theme.colorScheme.primary,
                    ),
                    label: '${Strings.playStreak} ${round.streak}',
                    color: theme.colorScheme.primary,
                  ),
                // العلامة أيقونة مش حرف: خط التطبيق مش فيه ✓، والحرف الغريب
                // بيطلع مربع فاضي على أجهزة كتير.
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${round.correct}',
                      style: theme.textTheme.labelLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.check_circle_rounded,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            // صورة الشخصية في كارت السؤال: واقفة بطولها، وملّالة بلوكها.
            //
            // ملفات الرسم فيها فراغ شفاف كبير على الجانبين (الجسم ~٣٣٪ من عرض
            // الملف)، فمربع ١٢٠×١٢٠ كان بيوري الجسم صغير ويسيب فراغ حواليه.
            // هنا البلوك واخد نسبة الجسم، والصورة `cover` بتقص الفراغ الشفاف
            // نفسه، فالجسم بيملأ البلوك. الپانل أبيض في الوضعين زي كارت
            // الشخصية، فبقايا الهالة الفاتحة مش بتبان على الغامق.
            if (character != null)
              Center(
                child: Builder(
                  builder: (context) {
                    final screen = MediaQuery.sizeOf(context).width;
                    // الارتفاع المتاح بيتغير مع طول السؤال: صح/خطأ ببديلين
                    // بتسيب مساحة أكبر للشخصية، والاختيار بأربع بدائل بياخد
                    // مساحة أكبر، فالشخصية بتبقى أصغر عشان الخيارات ما تنزلش
                    // تحت الشاشة.
                    final share = question.options.length <= 2 ? 0.56 : 0.42;
                    final bodyHeight =
                        (screen * share).clamp(130.0, 215.0).toDouble();
                    // نسبة البلوك: أوسع شوية من أضيق جسم (٠.٣٣) عشان الرسم
                    // الأعرض (زي لبس الأزهر) ما يتقصّش من الجانبين. الفراغ
                    // الزيادة شفاف وأبيض على الپانل، فمش بيبان.
                    const bodyAspect = 0.40;
                    final bodyWidth = bodyHeight * bodyAspect;
                    return Container(
                      width: bodyWidth + 18,
                      height: bodyHeight + 10,
                      alignment: Alignment.bottomCenter,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: CharacterView(
                        character: character,
                        mood: mood,
                        size: bodyWidth,
                        height: bodyHeight,
                        fit: BoxFit.cover,
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 8),
            // وصف الشخصية الطويل مكانه معرض الشخصيات، مش فوق كل سؤال:
            // طوله بيزق الاختيارات لتحت على شاشة الموبايل.
            const SizedBox(height: 8),
            // الرسم فوق نص السؤال، زي القديمة: سؤال فيه صورة بيتعرض بصورة.
            if ((question.imagePath ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    question.imagePath!,
                    height: 150,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stack) => Container(
                      height: 150,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        Strings.playImageMissing,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ),
                ),
              ),
            Text(
              isolateMath(question.prompt),
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            if (!round.isAnswered)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // وسايل المساعدة التلاتة، زي اللعبة القديمة: شيل اتنين،
                    // تلميح، تخطي.
                    if (question.kind == QuestionKind.choice)
                      OutlinedButton.icon(
                        onPressed: round.fiftyUsed
                            ? null
                            : () => ref
                                .read(playControllerProvider.notifier)
                                .useFifty(),
                        icon: const Icon(Icons.remove_circle_outline, size: 18),
                        label: const Text(Strings.playFifty),
                      ),
                    OutlinedButton.icon(
                      onPressed: round.hintsExhausted || hintBlocked
                          ? null
                          : () => ref
                              .read(playControllerProvider.notifier)
                              .useHint(),
                      icon: const Icon(Icons.lightbulb_outline, size: 18),
                      label: Text(_hintLabel(round, hintBlocked)),
                    ),
                    // التخطي بيعدي السؤال من غير ما يتبعت حاجة، فمفيش نقاط.
                    TextButton.icon(
                      onPressed: () =>
                          ref.read(playControllerProvider.notifier).skip(),
                      icon: const Icon(Icons.skip_next_rounded, size: 18),
                      label: const Text(Strings.playSkip),
                    ),
                  ],
                ),
              ),
            // التلميحات اللي اتفتحت، الأول مجاني والتاني بـ٥، زي القديمة.
            for (var i = 0; i < round.hints.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.tertiary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.lightbulb_rounded,
                          size: 18, color: theme.colorScheme.tertiary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          round.hints[i],
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (question.kind == QuestionKind.written)
              _WrittenAnswerField(
                // A new question starts with an empty box.
                key: ValueKey(question.id),
                enabled: !round.isAnswered,
                onSubmit: (text) => ref
                    .read(playControllerProvider.notifier)
                    .answerWritten(text),
              )
            else if (question.kind == QuestionKind.trueFalse)
              // صح/خطأ زي نشاط الوزارة: عبارة واحدة وزرارين جنب بعض.
              Row(
                children: [
                  for (var option = 0;
                      option < question.options.length;
                      option++) ...[
                    if (option > 0) const SizedBox(width: 12),
                    Expanded(
                      child: _OptionButton(
                        minHeight: 84,
                        label: isolateMath(question.options[option]),
                        state: _optionState(question, option, round),
                        onTap: round.isAnswered
                            ? null
                            : () => ref
                                .read(playControllerProvider.notifier)
                                .answer(option),
                      ),
                    ),
                  ],
                ],
              )
            else ...[
              for (var option = 0; option < question.options.length; option++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _OptionButton(
                    minHeight: 60,
                    label: isolateMath(question.options[option]),
                    state: _optionState(question, option, round),
                    onTap:
                        round.isAnswered || round.fiftyHidden.contains(option)
                            ? null
                            : () => ref
                                .read(playControllerProvider.notifier)
                                .answer(option),
                  ),
                ),
            ],
            if (round.isAnswered) ...[
              const SizedBox(height: 8),
              Text(
                round.lastWasCorrect ? Strings.playCorrect : Strings.playWrong,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: round.lastWasCorrect
                      ? theme.colorScheme.primary
                      : theme.colorScheme.error,
                ),
              ),
              if (question.explanation.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(isolateMath(question.explanation), style: theme.textTheme.bodyMedium),
              ],
              const SizedBox(height: 6),
              if (round.submitting)
                Text(
                  Strings.playSaving,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                )
              else if (round.outcome != null)
                Text(
                  attemptMessage(round.outcome!),
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              const SizedBox(height: 12),
              // الزرار بينزل في الشاشة لوحده أول ما يظهر: الطالب مايدورش عليه
              // تحت السؤال والتلميحات.
              _Reveal(
                child: FilledButton(
                  onPressed: () =>
                      ref.read(playControllerProvider.notifier).next(),
                  child: Text(
                    round.index + 1 >= round.questions.length
                        ? Strings.playFinish
                        : Strings.playNext,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  _OptionState _optionState(Question question, int option, RoundState round) {
    if (!round.isAnswered && round.fiftyHidden.contains(option)) {
      return _OptionState.eliminated;
    }
    if (!round.isAnswered) return _OptionState.idle;
    if (question.acceptsOption(option)) return _OptionState.correct;
    if (option == round.selected) return _OptionState.wrong;
    return _OptionState.idle;
  }
}

enum _OptionState { idle, correct, wrong, eliminated }

/// The name of the round, the way the old game printed it above the question.
String _modeLabel(RoundMode mode) {
  switch (mode) {
    case RoundMode.quick:
      return Strings.modeQuick;
    case RoundMode.daily:
      return Strings.modeDaily;
    case RoundMode.mistakes:
      return Strings.modeMistakes;
  }
}

/// Opens WhatsApp with the result already written, the way the old game's share
/// button did. WhatsApp is the app the students actually use here, and it takes
/// the words straight in the link, so there is no copy-and-paste step.
Future<void> _shareResult(
  BuildContext context, {
  required RoundState round,
  required RoundVerdict verdict,
}) async {
  final text = shareTextFor(round: round, verdict: verdict);
  final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}');
  var opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    opened = false;
  }
  if (!context.mounted || opened) return;
  // مفيش واتساب على الجهاز: بنقول للطالب بدل ما الزرار يبان كأنه مابيعملش حاجة.
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text(Strings.playShareFailed)),
  );
}

/// The words the student sends to a friend, in the old game's own shape:
/// the points, how many were right, the accuracy, and the challenge.
String shareTextFor(
    {required RoundState round, required RoundVerdict verdict}) {
  final grade = round.questions.isEmpty ? '' : round.questions.first.grade;
  final gradeName = grade == '' ? '' : ' · ${Strings.gradeName(grade as int)}';
  return 'جبت ${round.earned} جنيه في ${Strings.appName}$gradeName!\n'
      '${verdict.correct} صح من ${round.questions.length}، ودقة ${verdict.accuracy}%.\n'
      'تقدر تغلبني؟';
}

/// The question the student got wrong, from the round that is still on screen.
String? _promptOf(RoundState round, String id) {
  for (final question in round.questions) {
    if (question.id == id) return question.prompt;
  }
  return null;
}

/// What the hint button says right now: free, then its price, then "nothing
/// left", and "needs 5" when the purse cannot cover the second one.
String _hintLabel(RoundState round, bool blocked) {
  if (round.hintsExhausted) return Strings.playHintNone;
  if (round.hints.length == 1) {
    return blocked ? Strings.playHintNeedsFive : Strings.playHintPaid;
  }
  return Strings.playHintFree;
}

/// 1 easy, 2 medium, 3 hard, in the student's words.
String _difficultyLabel(int difficulty) {
  if (difficulty <= 1) return Strings.difficultyEasy;
  if (difficulty == 2) return Strings.difficultyMedium;
  return Strings.difficultyHard;
}

/// A small rounded label: the purse, the difficulty, the streak.
class _Chip extends StatelessWidget {
  const _Chip({this.leading, required this.label, required this.color});

  /// The little mark before the number: the safe, or the streak flame.
  final Widget? leading;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: Theme.of(context)
                .textTheme
                .labelMedium
                ?.copyWith(color: color, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/// The two term names, in the words the app uses everywhere.
String _termLabel(int term) =>
    term == 1 ? Strings.playTermOne : Strings.playTermTwo;

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    required this.label,
    required this.state,
    required this.onTap,
    this.minHeight = 0,
  });

  /// الارتفاع الأدنى للبديل. سؤال صح/خطأ عنده بديلين بس، فبيكبروا عشان
  /// الكارت ما يخلصش ويسيب نص الشاشة فاضي.
  final double minHeight;

  final String label;
  final _OptionState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Color background;
    final Color border;
    switch (state) {
      case _OptionState.correct:
        background = theme.colorScheme.primary.withValues(alpha: 0.14);
        border = theme.colorScheme.primary;
      case _OptionState.wrong:
        background = theme.colorScheme.errorContainer;
        border = theme.colorScheme.error;
      case _OptionState.eliminated:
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
        constraints: BoxConstraints(minHeight: minHeight),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border),
        ),
        child: Text(
          label,
          style: state == _OptionState.eliminated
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

class _FinishedCard extends ConsumerWidget {
  const _FinishedCard({required this.round});

  final RoundState round;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final character = ref.watch(roundCharacterProvider).valueOrNull;
    final hasMistakes = ref.watch(mistakeStoreProvider).read().isNotEmpty;
    // الحصالة وأفضل حصالة، زي كارت النتيجة القديم.
    final purse = ref.watch(balanceControllerProvider)?.balance;
    // أول مرة الشخصية تظهر للطالب، بتقدم نفسها مرة واحدة.
    if (character != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        maybeIntroduceCharacter(context, ref, character);
      });
    }
    final bestPurse = ref.watch(purseHistoryProvider).best();
    final verdict = verdictFor(
      correct: round.correct,
      answered: round.answered,
      total: round.questions.length,
    );

    // The card is the last thing on a long page: a student who just answered
    // the final question would otherwise land in the middle of it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = context.findRenderObject();
      if (box != null) {
        Scrollable.ensureVisible(
          context,
          alignment: 0.05,
          duration: const Duration(milliseconds: 350),
        );
      }
    });

    // الكونفيتي بيقع في الحواف حوالين الكارت، مش فوق الكلام: الكارت بيتحط
    // فوقه فيغطي النص كله، فالكونفيتي يبان بس في المسافات حواليه.
    return Stack(
      children: [
        if (verdict.accuracy >= 60)
          const Positioned.fill(child: ConfettiBurst(pieces: 56)),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                // فوق: اسم الطالب وصورته، وجنبه «اعرف أكتر» — سطر واحد
                // مضغوط، وبعده الشخصية، وبعدها العنوان على طول.
                Row(
                  children: [
                    const StudentAvatar(size: 40, onLight: true),
                    const Spacer(),
                    if (character != null)
                      TextButton(
                        onPressed: () => showDialog<void>(
                          context: context,
                          builder: (dialogContext) => AlertDialog(
                            title: Text(character.name),
                            content: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CharacterView(
                                  character: character,
                                  mood: CharacterMood.idle,
                                  size: 110,
                                  showPlaceholder: true,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  character.personality.isEmpty
                                      ? Strings.characterIntroBody
                                      : character.personality,
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                            actions: [
                              FilledButton(
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(),
                                child: const Text(Strings.characterIntroOk),
                              ),
                            ],
                          ),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 32),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text(Strings.characterKnowMore),
                      ),
                  ],
                ),
                if (character != null)
                  CharacterView(
                    character: character,
                    mood: CharacterMood.celebrating,
                    size: 120,
                  ),
                const SizedBox(height: 8),
                const SizedBox(height: 12),
                // الشهادة: عبارة على حسب المستوى ونجوم، زي اللعبة القديمة.
                Text(
                  verdict.title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  verdict.sub,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Icon(
                        i < verdict.stars
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 26,
                        color: theme.colorScheme.tertiary,
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${Strings.playScore} ${round.correct} ${Strings.playOf} ${round.questions.length}',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (purse != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '${Strings.balanceLabel}: $purse · '
                      '${Strings.playBestPurse}: ${bestPurse > purse ? bestPurse : purse}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                const SizedBox(height: 4),
                // عدد الصح والغلط والدقة، كل واحد لوحده.
                Text(
                  '${Strings.playCorrectCount}: ${verdict.correct} · '
                  '${Strings.playWrongCount}: ${verdict.wrong} · '
                  '${Strings.playAccuracy}: ${verdict.accuracy}%',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  '${Strings.playServerPoints}: ${round.earned}',
                  style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800, color: theme.colorScheme.primary),
                ),
                // متتالية واحد مش إنجاز يستاهل سطر، وبتلخبط لو الصح صفر.
                if (round.skipped > 0 || round.bestStreak > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      [
                        if (round.skipped > 0)
                          '${Strings.playSkipped}: ${round.skipped}',
                        if (round.bestStreak > 1)
                          '${Strings.playBestStreak}: ${round.bestStreak}',
                      ].join(' · '),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                const SizedBox(height: 6),
                // Two numbers on one card need one line saying why they differ,
                // otherwise "0 من 5" next to "20" reads as a contradiction.
                Text(
                  Strings.playScoreNote,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                if (round.missed.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      Strings.playMissedTitle,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final id in round.missed.take(5))
                    if (_promptOf(round, id) != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // علامة «غلط» بتاخد لون الخطأ من الثيم، مش لون
                            // ثابت، عشان تبان في اللايت والدارك.
                            Icon(Icons.close_rounded,
                                size: 16, color: theme.colorScheme.error),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                isolateMath(_promptOf(round, id)!),
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                  if (round.missed.length > 5)
                    Text(
                      '+${round.missed.length - 5}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  const SizedBox(height: 8),
                  // جولة من الأخطاء المحفوظة على الموبايل، زي «اختبر نفسك».
                  if (hasMistakes)
                    OutlinedButton.icon(
                      onPressed: () => ref
                          .read(playControllerProvider.notifier)
                          .reviewMistakes(),
                      icon: const Icon(Icons.replay_rounded, size: 18),
                      label: const Text(Strings.playReviewMistakes),
                    ),
                ],
                const SizedBox(height: 12),
                // نفس نص اللعبة القديمة: النقاط، الدقة، و«تقدر تغلبني؟».
                OutlinedButton.icon(
                  onPressed: () =>
                      _shareResult(context, round: round, verdict: verdict),
                  icon: const Icon(Icons.share_rounded, size: 18),
                  label: const Text(Strings.playShare),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () =>
                      ref.read(playControllerProvider.notifier).restart(),
                  child: const Text(Strings.playAgain),
                ),
                const SizedBox(height: 4),
                // Back to the subjects: a student who finishes one subject often
                // wants another, not the same five questions again.
                TextButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text(Strings.playOtherSubject),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// ينزّل الشاشة على حاجة أول ما تظهر.
///
/// The next button appears only after an answer, and by then the question, the
/// options and the hint boxes can push it below the fold. This scrolls it into
/// view once, when it is first built.
class _Reveal extends StatefulWidget {
  const _Reveal({required this.child});

  final Widget child;

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.85,
        duration: const Duration(milliseconds: 250),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The answer box for a written question.
///
/// The student types, the button sends what was typed, and the round shows
/// whatever the server decided. Nothing is compared on the phone.
class _WrittenAnswerField extends StatefulWidget {
  const _WrittenAnswerField({
    super.key,
    required this.enabled,
    required this.onSubmit,
  });

  final bool enabled;
  final void Function(String text) onSubmit;

  @override
  State<_WrittenAnswerField> createState() => _WrittenAnswerFieldState();
}

class _WrittenAnswerFieldState extends State<_WrittenAnswerField> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    widget.onSubmit(text);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          enabled: widget.enabled,
          textDirection: TextDirection.rtl,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) {
            if (widget.enabled) _send();
          },
          decoration: const InputDecoration(
            labelText: Strings.playWriteAnswer,
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: widget.enabled ? _send : null,
          child: const Text(Strings.playCheck),
        ),
      ],
    );
  }
}
