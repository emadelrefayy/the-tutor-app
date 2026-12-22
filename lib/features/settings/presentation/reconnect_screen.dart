import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/l10n/strings.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../balance/presentation/balance_controller.dart';
import '../../content/presentation/content_pack_controller.dart';
import '../../presence/domain/presence_snapshot.dart';
import '../../presence/presentation/presence_controller.dart';
import '../../stats/presentation/stats_controller.dart';

/// «إعادة ربط بالداتابيز» — كانت «إعادة الضبط».
///
/// القديمة كانت بتمسح أرقام الموبايل. عماد طلب إن الزرار يعمل حاجة مفيدة:
/// يشوف الاتصال من جديد، ويوريه مين أونلاين ومين مش فاتح اللعبة دلوقتي.
/// مسح أرقام الموبايل فضل موجود، بس في آخر الشاشة تحت — مش هو الزرار.
class ReconnectScreen extends ConsumerStatefulWidget {
  const ReconnectScreen({super.key});

  @override
  ConsumerState<ReconnectScreen> createState() => _ReconnectScreenState();
}

class _ReconnectScreenState extends ConsumerState<ReconnectScreen> {
  bool _busy = false;
  String? _message;
  DateTime? _checkedAt;

  /// بيعيد الربط: يطلب من كل حاجة بتتكلم مع السيرفر إنها تبدأ من جديد،
  /// وبعدين يستنى أول رد (أو ١٢ ثانية وخلاص).
  Future<void> _reconnect() async {
    setState(() {
      _busy = true;
      _message = null;
    });

    ref.invalidate(presenceProvider);
    ref.invalidate(myAccountProvider);
    ref.invalidate(schoolPackProvider);
    // نبضة حضور على طول، ودفع أي رصيد متأخر.
    await ref.read(balanceControllerProvider.notifier).syncNow();

    PresenceSnapshot snapshot = const PresenceSnapshot.empty();
    try {
      snapshot = await ref
          .read(presenceProvider.future)
          .timeout(const Duration(seconds: 12));
    } catch (_) {
      // مفيش رد — يعني لسه أوفلاين.
    }

    if (!mounted) return;
    final online = snapshot.source != PresenceSource.unknown;
    setState(() {
      _busy = false;
      _checkedAt = DateTime.now();
      _message =
          online ? Strings.reconnectDoneOnline : Strings.reconnectDoneOffline;
    });
  }

  /// مسح أرقام الموبايل بس — الأخطاء وأرقام الجولات وتحدي اليوم وأفضل حصالة.
  /// الرصيد والسجل على السيرفر ما بيتلمسوش.
  Future<void> _wipeLocal() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(Strings.settingsReset),
        content: const Text(Strings.settingsResetAsk),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text(Strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(Strings.settingsReset),
          ),
        ],
      ),
    );
    if (sure != true) return;

    final store = ref.read(keyValueStoreProvider);
    await ref.read(mistakeStoreProvider).clear();
    await store.remove('stats_v1');
    await store.remove('daily_challenge_v1');
    await store.remove('best_purse_v1');
    ref.invalidate(statsControllerProvider);
    ref.invalidate(dailyStoreProvider);
    ref.invalidate(purseHistoryProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text(Strings.settingsResetDone)),
    );
    setState(() {});
  }

  String _time(DateTime? value) {
    if (value == null) return '—';
    final local = value.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final snapshot = ref.watch(presenceProvider).valueOrNull;
    final session = ref.watch(currentSessionProvider);
    final online = snapshot != null &&
        snapshot.source != PresenceSource.unknown;
    final students = snapshot?.online ?? const <OnlineStudent>[];
    final updatedAt = _checkedAt ?? snapshot?.updatedAt;

    return Scaffold(
      appBar: AppBar(title: const Text(Strings.reconnectTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // حالة الجهاز: متصل / مش متصل، وآخر مرة شاف السيرفر.
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        online
                            ? Icons.cloud_done_rounded
                            : Icons.cloud_off_rounded,
                        color: online
                            ? theme.colorScheme.tertiary
                            : theme.colorScheme.error,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        Strings.reconnectYourStatus,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const Spacer(),
                      Text(
                        online
                            ? Strings.reconnectOnline
                            : Strings.reconnectOffline,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: online
                              ? theme.colorScheme.tertiary
                              : theme.colorScheme.error,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${Strings.reconnectUpdated}: ${_time(updatedAt)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (_message != null) ...[
                    const SizedBox(height: 8),
                    Text(_message!, style: theme.textTheme.bodyMedium),
                  ],
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _busy ? null : _reconnect,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.sync_rounded, size: 20),
                    label: Text(
                      _busy ? Strings.reconnectChecking : Strings.reconnectDo,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // مين أونلاين دلوقتي — الأسماء اللي اللعبة شايفاها.
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.groups_rounded,
                          size: 20, color: theme.colorScheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        Strings.reconnectWhoTitle,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const Spacer(),
                      if (online)
                        Text(
                          '${students.length}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (!online)
                    Text(
                      Strings.reconnectDoneOffline,
                      style: theme.textTheme.bodyMedium,
                    )
                  else if (students.isEmpty)
                    Text(
                      Strings.reconnectNobody,
                      style: theme.textTheme.bodyMedium,
                    )
                  else
                    for (final student in students)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor:
                              theme.colorScheme.primaryContainer,
                          child: Text(
                            student.displayName.isEmpty
                                ? '?'
                                : student.displayName.characters.first,
                            style: TextStyle(
                              color: theme.colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        title: Text(
                          student.studentId == session?.studentId
                              ? '${student.displayName} (أنت)'
                              : student.displayName,
                        ),
                        subtitle: Text(Strings.gradeName(student.grade)),
                      ),
                  const SizedBox(height: 6),
                  Text(
                    Strings.reconnectGradeOnly,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          // اللي كان الزرار القديم بيعمله — تحت، وبهدوء.
          TextButton.icon(
            onPressed: _wipeLocal,
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.onSurfaceVariant,
            ),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text(Strings.settingsReset),
          ),
        ],
      ),
    );
  }
}
