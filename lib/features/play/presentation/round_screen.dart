import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'play_view.dart';

/// One round, on its own screen.
///
/// The round gets the whole screen because it is the game: the student is
/// answering, not browsing. The subject it belongs to is the title, so the
/// student always knows which book the questions come from.
class RoundScreen extends ConsumerWidget {
  const RoundScreen({super.key, required this.subjectName});

  final String subjectName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(subjectName)),
      body: SafeArea(
        // الكارت بياخد طول الشاشة على الأقل: سؤال صح/خطأ عنده بديلين بس،
        // فمن غير كده الكارت بيخلص ويسيب نص الشاشة فاضي.
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight - 36),
              child: const PlayView(),
            ),
          ),
        ),
      ),
    );
  }
}
