import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../domain/character.dart';
import 'avatar_controller.dart';
import 'characters_controller.dart';

/// اسم الطالب وصورته: وش الشخصية اللي اختارها، مش رسم ثابت.
///
/// بتظهر في شاشة النتيجة وفي تقرير الأداء وبروفايل «أنا»، زي اللعبة القديمة.
class StudentAvatar extends ConsumerWidget {
  const StudentAvatar({
    super.key,
    this.size = 56,
    this.onLight = false,
    this.showName = true,
  });

  final double size;

  /// على خلفية فاتحة (كارت) بنكتب بلون النص العادي.
  final bool onLight;

  final bool showName;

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
        ClipOval(
          child: Image.asset(
            picked.avatarPath,
            height: size,
            width: size,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stack) => SizedBox(
              height: size,
              width: size,
              child: Icon(
                Icons.person,
                size: size * 0.7,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
        if (showName) ...[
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
      ],
    );
  }
}
