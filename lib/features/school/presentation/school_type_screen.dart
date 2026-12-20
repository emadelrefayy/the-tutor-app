import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/school_type.dart';
import 'school_type_controller.dart';

/// "Which school are you in?" — asked once, right after the first login.
///
/// [canGoBack] is false the first time: the answer changes what a subject is,
/// so the app waits for it rather than picking one. Opened again from the
/// settings row, it is true, and a student who came to look leaves unchanged.
class SchoolTypeScreen extends ConsumerWidget {
  const SchoolTypeScreen({super.key, this.canGoBack = false});

  final bool canGoBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final chosen = ref.watch(schoolTypeProvider);

    final body = SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    height: 84,
                    width: 84,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppTheme.gold,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.school_rounded,
                        size: 44, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'اختار نوع مدرستك',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  'الاختيار ده بيحدد لغة الرياضيات والعلوم',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 24),
                for (final type in SchoolType.values) ...[
                  _TypeCard(
                    type: type,
                    selected: chosen == type,
                    onTap: () async {
                      await ref
                          .read(schoolTypeControllerProvider.notifier)
                          .choose(type);
                      if (!context.mounted) return;
                      if (!canGoBack) return;
                      Navigator.of(context).pop();
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 8),
                Text(
                  'تقدر تغيّره في أي وقت من تبويب «أنا».',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (canGoBack) {
      return Scaffold(
        appBar: AppBar(title: const Text('نوع المدرسة')),
        body: body,
      );
    }

    // No back button and no system back: the answer is the point of the screen.
    return PopScope(
      canPop: false,
      child: Scaffold(body: body),
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final SchoolType type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected
          ? theme.colorScheme.primaryContainer
          : theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          child: Row(
            children: [
              Icon(
                type == SchoolType.government
                    ? Icons.translate_rounded
                    : Icons.language_rounded,
                size: 28,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      type.label,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      type.detail,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(Icons.check_circle_rounded,
                    color: theme.colorScheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}
