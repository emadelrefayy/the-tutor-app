import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
        return const _LobbyScreen();
      case SessionPhase.playing:
        return const _PlayScreen();
      case SessionPhase.result:
        return const _ResultScreen();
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
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('السيشن')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (ui.error != null)
              Text(ui.error!, style: const TextStyle(color: Colors.red)),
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
            DropdownButtonFormField<String?>(
              initialValue: _subject,
              decoration: const InputDecoration(labelText: 'المادة'),
              items: const [
                DropdownMenuItem<String?>(value: null, child: Text('كل المواد')),
                DropdownMenuItem<String?>(value: 'math', child: Text('رياضيات')),
                DropdownMenuItem<String?>(value: 'arabic', child: Text('عربي')),
                DropdownMenuItem<String?>(value: 'science', child: Text('علوم')),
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
  const _LobbyScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ui = ref.watch(sessionControllerProvider);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('غرفة الانتظار'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => ref.read(sessionControllerProvider.notifier).leave(),
          ),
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
              FilledButton(
                onPressed: () => ref.read(sessionControllerProvider.notifier).start(),
                child: const Text('ابدأ'),
              )
            else
              const Center(child: Text('مستنيين صاحب السيشن يبدأ')),
          ],
        ),
      ),
    );
  }
}

// ===== شاشة اللعب =====

class _PlayScreen extends ConsumerStatefulWidget {
  const _PlayScreen();

  @override
  ConsumerState<_PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends ConsumerState<_PlayScreen> {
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
    final ui = ref.watch(sessionControllerProvider);
    final state = ui.state;
    if (state == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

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
            LinearProgressIndicator(
              value: questions.isEmpty ? 0 : (index + 1) / questions.length,
            ),
            const SizedBox(height: 20),
            Text(question.prompt, style: const TextStyle(fontSize: 20)),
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
                          await ref.read(sessionControllerProvider.notifier).answer(
                                position: question.position,
                                chosen: i,
                              );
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
  const _ResultScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ui = ref.watch(sessionControllerProvider);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('الترتيب')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            ...ui.standings.map(
              (s) => ListTile(
                leading: CircleAvatar(child: Text('${s.rank}')),
                title: Text(s.name),
                trailing: Text('${s.score} نقطة · ${s.correct} صح'),
              ),
            ),
            if (ui.standings.isEmpty) const Center(child: Text('مفيش نتائج')),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => ref.read(sessionControllerProvider.notifier).rematch(),
              child: const Text('ريماتش'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => ref.read(sessionControllerProvider.notifier).leave(),
              child: const Text('خروج'),
            ),
          ],
        ),
      ),
    );
  }
}
