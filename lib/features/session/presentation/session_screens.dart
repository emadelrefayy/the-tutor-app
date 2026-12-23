import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/bidi_text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content/domain/subject_catalog.dart';
import '../../school/presentation/school_type_controller.dart';

import '../../auth/presentation/auth_controller.dart';
import '../../content/domain/curriculum.dart';
import '../../content/presentation/content_pack_controller.dart';
import 'session_controller.dart';

/// الشاشة الأم للسيشن: بتعرض المرحلة الحالية.
class SessionScreen extends ConsumerWidget {
  const SessionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ui = ref.watch(sessionControllerProvider);
    switch (ui.phase) {
      case SessionPhase.idle:
        return const _JoinOrCreateScreen();
      case SessionPhase.lobby:
        return _LobbyScreen();
      case SessionPhase.playing:
        return _PlayScreen();
      case SessionPhase.result:
        return _ResultScreen();
    }
  }
}

// ===== شاشة البداية: إنشاء أو انضمام =====

class _JoinOrCreateScreen extends ConsumerStatefulWidget {
  const _JoinOrCreateScreen();

  @override
  ConsumerState<_JoinOrCreateScreen> createState() => _JoinOrCreateScreenState();
}

class _JoinOrCreateScreenState extends ConsumerState<_JoinOrCreateScreen> {
  final _code = TextEditingController();
  int _count = 10;
  String? _subject;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(sessionControllerProvider);
    // مواد الصف من المنهج، وأسماؤها من البنك (نفس مصدر شاشة المواد).
    final grade = ref.watch(currentSessionProvider)?.grade ?? 1;
    final pack = ref.watch(schoolPackProvider).valueOrNull;
    final subjects = curriculumSubjects[grade] ?? const <String>[];
    final subjectNames = <String, String>{
      for (final subject in pack?.subjects ?? const []) subject.id: subject.name,
    };
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('السيشن')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (ui.error != null)
              Text(ui.error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 8),
            // ---- إنشاء سيشن ----
            const Text('اعمل سيشن جديدة', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _count,
              decoration: const InputDecoration(labelText: 'عدد الأسئلة'),
              items: const [10, 15, 20, 25, 30, 40, 50]
                  .map((n) => DropdownMenuItem(value: n, child: Text('$n')))
                  .toList(),
              onChanged: (v) => setState(() => _count = v ?? 10),
            ),
            const SizedBox(height: 12),
            // المواد بتيجي من منهج الصف (curriculumSubjects) ومن البنك، مش
            // من قائمة مكتوبة هنا. القائمة القديمة كانت ٣ مواد بس، فطالب
            // صف خامس مكانش يشوف إنجليزي ولا دين ولا اجتماعيات ولا حاسب.
            DropdownButtonFormField<String?>(
              key: ValueKey('session-subject-$grade'),
              initialValue: subjects.contains(_subject) ? _subject : null,
              decoration: const InputDecoration(labelText: 'المادة'),
              items: [
                const DropdownMenuItem<String?>(
                    value: null, child: Text('كل المواد')),
                for (final id in subjects)
                  DropdownMenuItem<String?>(
                    value: id,
                    child: Text(subjectName(id, ref.watch(schoolTypeProvider),
                        fallback: subjectNames[id])),
                  ),
              ],
              onChanged: (v) => setState(() => _subject = v),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: ui.busy
                  ? null
                  : () => ref
                      .read(sessionControllerProvider.notifier)
                      .create(subject: _subject, questionCount: _count),
              child: const Text('اعمل السيشن'),
            ),
            const Divider(height: 40),
            // ---- انضمام بكود ----
            const Text('عندك كود؟', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(
              controller: _code,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'الكود'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: ui.busy
                  ? null
                  : () => ref
                      .read(sessionControllerProvider.notifier)
                      .join(_code.text.trim().toUpperCase()),
              child: const Text('انضم'),
            ),
          ],
        ),
      ),
    );
  }
}

// ===== غرفة الانتظار =====

class _LobbyScreen extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ui = ref.watch(sessionControllerProvider);
    return SessionLobbyView(
      ui: ui,
      onStart: () => ref.read(sessionControllerProvider.notifier).start(),
      onLeave: () => ref.read(sessionControllerProvider.notifier).leave(),
    );
  }
}

/// غرفة الانتظار بشكلها بس، من غير أي قراءة من السيرفر.
///
/// الشكل مفصول عن الحالة عشان ينفع يتجرّب لوحده في الاختبارات.
class SessionLobbyView extends StatelessWidget {
  const SessionLobbyView({super.key, required this.ui, required this.onStart, required this.onLeave});

  final SessionUiState ui;
  final VoidCallback onStart;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('غرفة الانتظار'),
          leading: IconButton(icon: const Icon(Icons.close), onPressed: onLeave),
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: Text(
                ui.code,
                style: const TextStyle(fontSize: 44, fontWeight: FontWeight.bold, letterSpacing: 6),
              ),
            ),
            const Center(child: Text('قول الكود لأصحابك')),
            const SizedBox(height: 8),
            Center(
              child: Text('${ui.questionCount} سؤال · ${ui.durationSeconds} ثانية للسؤال'),
            ),
            const Divider(height: 32),
            ...ui.players.map(
              (p) => ListTile(
                leading: const Icon(Icons.person),
                title: Text(p.name),
              ),
            ),
            if (ui.players.isEmpty) const Center(child: Text('لسه محدش دخل')),
            const SizedBox(height: 24),
            if (ui.isHost)
              FilledButton(onPressed: onStart, child: const Text('ابدأ'))
            else
              const Center(child: Text('مستنيين صاحب السيشن يبدأ')),
          ],
        ),
      ),
    );
  }
}

// ===== شاشة اللعب =====

class _PlayScreen extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ui = ref.watch(sessionControllerProvider);
    // زر الرجوع (الأندرويد أو سهم الشاشة) في نص اللعب ما بيخرجش صامت:
    // بيسأل الأول، لأن الخروج معناه إنه مش هيكمّل الأسئلة الباقية.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('تخرج من السيشن؟'),
            content: const Text('لو خرجت دلوقتي مش هتكمّل الأسئلة الباقية.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('كمّل'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('اخرج'),
              ),
            ],
          ),
        );
        if (leave == true) {
          ref.read(sessionControllerProvider.notifier).leave();
        }
      },
      child: SessionPlayView(
        ui: ui,
        onAnswer: (position, chosen) => ref
            .read(sessionControllerProvider.notifier)
            .answer(position: position, chosen: chosen),
      ),
    );
  }
}

/// شاشة اللعب بشكلها: السؤال والخيارات والتايمر.
///
/// بتستقبل الحالة من بره، وبتنبّه بالسؤال اللي الطالب جاوبه،
/// فبتنفع تتجرّب من غير سيرفر.
class SessionPlayView extends StatefulWidget {
  const SessionPlayView({super.key, required this.ui, required this.onAnswer});

  final SessionUiState ui;
  final Future<void> Function(int position, int chosen) onAnswer;

  @override
  State<SessionPlayView> createState() => _SessionPlayViewState();
}

class _SessionPlayViewState extends State<SessionPlayView> {
  Timer? _ticker;
  int _position = 0;
  int? _chosen;

  @override
  void initState() {
    super.initState();
    // عدّاد محلي بيتحرك كل ثانية عشان الشاشة تبقى حية،
    // والحقيقة بتيجي من السيرفر مع كل poll.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.ui.state;
    if (state == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final questions = state.questions;
    if (questions.isEmpty) {
      return const Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: Center(child: Text('مفيش أسئلة في السيشن دي'))),
      );
    }

    final index = _position.clamp(0, questions.length - 1);
    final question = questions[index];
    final answered = state.answers.any((a) => a.position == question.position);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text('سؤال ${index + 1} من ${questions.length}'),
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(child: Text('${state.secondsLeft} ث')),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            LinearProgressIndicator(value: (index + 1) / questions.length),
            const SizedBox(height: 20),
            mathText(question.prompt, style: const TextStyle(fontSize: 20)),
            const SizedBox(height: 20),
            ...List.generate(question.options.length, (i) {
              final isChosen = _chosen == i;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: isChosen ? Colors.amber.withValues(alpha: 0.25) : null,
                    padding: const EdgeInsets.all(16),
                  ),
                  onPressed: answered
                      ? null
                      : () async {
                          setState(() => _chosen = i);
                          await widget.onAnswer(question.position, i);
                          if (!mounted) return;
                          setState(() {
                            _chosen = null;
                            if (_position < questions.length - 1) _position++;
                          });
                        },
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(question.options[i]),
                  ),
                ),
              );
            }),
            const SizedBox(height: 16),
            Text('نقطك: ${state.myScore} · صح: ${state.myCorrect}'),
          ],
        ),
      ),
    );
  }
}

// ===== شاشة النتيجة =====

class _ResultScreen extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ui = ref.watch(sessionControllerProvider);
    return SessionResultView(
      ui: ui,
      onRematch: () => ref.read(sessionControllerProvider.notifier).rematch(),
      onLeave: () => ref.read(sessionControllerProvider.notifier).leave(),
    );
  }
}

/// الترتيب النهائي: المراكز، وريماتش، وخروج.
class SessionResultView extends StatelessWidget {
  const SessionResultView({
    super.key,
    required this.ui,
    required this.onRematch,
    required this.onLeave,
  });

  final SessionUiState ui;
  final VoidCallback onRematch;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('الترتيب')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (ui.wallet != null)
              Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('رصيد الجوالات',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      // الوحدة جنيه زي باقي اللعبة، والمحفظة نفسها منفصلة
                      // واسمها «رصيد الجوالات».
                      Text('${ui.wallet!.points} جنيه · ${ui.wallet!.wins} فوز · '
                          '${ui.wallet!.sessionsPlayed} جولة'),
                    ],
                  ),
                ),
              ),
            ...ui.standings.map(
              (s) => ListTile(
                leading: CircleAvatar(child: Text('${s.rank}')),
                title: Text(s.name),
                trailing: Text(
                  '${s.score} جنيه · صح ${s.correct} · غلط ${s.wrong}',
                ),
              ),
            ),
            if (ui.standings.isEmpty) const Center(child: Text('مفيش نتائج')),
            const SizedBox(height: 24),
            FilledButton(onPressed: onRematch, child: const Text('ريماتش')),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: onLeave, child: const Text('خروج')),
          ],
        ),
      ),
    );
  }
}
