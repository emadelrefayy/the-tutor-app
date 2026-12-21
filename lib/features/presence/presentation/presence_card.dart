import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../domain/presence_snapshot.dart';
import 'presence_controller.dart';

/// «مين معاك دلوقتي»: العدد، وأسماء أول كام طالب، و«شوف الكل»،
/// وترتيبك بين طلبة صفك، وحالة أوفلاين لو الإرسال واقف.
class PresenceCard extends ConsumerWidget {
  const PresenceCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final async = ref.watch(presenceProvider);
    final session = ref.watch(currentSessionProvider);
    final snapshot = async.valueOrNull;

    // أوفلاين: مفيش بيانات، أو الإرسال واقف من غير رد من السيرفر.
    final offline = snapshot == null ||
        snapshot.source == PresenceSource.unknown ||
        async.hasError;

    final sameGrade = snapshot == null || session == null
        ? const <OnlineStudent>[]
        : snapshot.online.where((s) => s.grade == session.grade).toList();
    final count = sameGrade.length;
    final myIndex =
        sameGrade.indexWhere((s) => s.studentId == session?.studentId);
    final names = sameGrade.take(3).map((s) => s.displayName).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'مين معاك دلوقتي',
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                if (offline)
                  Text(
                    'أوفلاين',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  )
                else
                  Text(
                    '$count معاك',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            if (offline)
              Text(
                'مش قادرين نشوف مين معاك دلوقتي. اللعب شغال عادي.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else ...[
              Text(
                names.isEmpty
                    ? 'مفيش حد تاني معاك دلوقتي — ابدأ إنت.'
                    : 'معاك: ${names.join(' · ')}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  if (myIndex >= 0)
                    Expanded(
                      child: Text(
                        'انت رقم ${myIndex + 1} من $count',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  // زر مضغوط زي كارت السلم: من غير المساحة الزايدة بتاعة
                  // الـTextButton الافتراضي.
                  TextButton(
                    onPressed: () => _showAll(context, sameGrade),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('شوف الكل'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// كل اللي معاك في صفك، بالاسم.
  void _showAll(BuildContext context, List<OnlineStudent> students) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: students.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: Text('مفيش حد تاني معاك دلوقتي.'),
              )
            : ListView.builder(
                shrinkWrap: true,
                itemCount: students.length,
                itemBuilder: (context, index) => ListTile(
                  leading: CircleAvatar(child: Text('${index + 1}')),
                  title: Text(students[index].displayName),
                  subtitle: Text('الصف ${students[index].grade}'),
                ),
              ),
      ),
    );
  }
}
