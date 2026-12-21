import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import 'play_controller.dart';
import 'play_view.dart';

/// «ديمو الصور»: بيتظهر بس لو البنك فيه أسئلة فيها رسم.
class ImageDemoButton extends ConsumerWidget {
  const ImageDemoButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.read(playControllerProvider.notifier).hasImageQuestions()) {
      return const SizedBox.shrink();
    }
    return Card(
      child: ListTile(
        leading: const Icon(Icons.image_outlined),
        title: const Text(Strings.playImageDemo),
        subtitle: const Text(Strings.playImageDemoNote),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          final started =
              ref.read(playControllerProvider.notifier).startImageDemo();
          if (!started) return;
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text(Strings.playImageDemo)),
                body: const SingleChildScrollView(
                  padding: EdgeInsets.all(16),
                  child: PlayView(),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
