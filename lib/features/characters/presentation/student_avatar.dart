import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../domain/character.dart';
import 'avatar_controller.dart';
import 'character_view.dart';
import 'characters_controller.dart';

/// اسم الطالب وصورته (الشخصية اللي اختارها) جنب بعض.
///
/// بتظهر في شاشة النتيجة وفي تقرير الأداء، زي اللعبة القديمة.
class StudentAvatar extends ConsumerWidget {
  const StudentAvatar({super.key, this.size = 56, this.onLight = false});

  final double size;

  /// على خلفية فاتحة (كارت) بنكتب بلون النص العادي.
  final bool onLight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final characters = ref.watch(charactersProvider).valueOrNull ?? const [];
    final chosen = ref.watch(avatarProvider);
    final session = ref.watch(currentSessionProvider);

    if (characters.isEmpty || session == null) return const SizedBox.shrink();

    Character? picked;
    for (final c in characters) {
      if (c.id == chosen) picked = c;
    }
    picked ??= characters.first;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: size,
          width: size,
          child: CharacterView(character: picked, size: size),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            session.displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: onLight ? null : theme.colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}
