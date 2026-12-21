import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:exam_night/core/l10n/failure_text.dart';
import 'package:exam_night/core/l10n/strings.dart';
import '../domain/roster_student.dart';
import 'dashboard_controller.dart';
import 'honour_tab.dart';
import 'week_board_tab.dart';

/// His dashboard: three lists behind one key.
///
/// The roster is who exists, the week board is who scored what this week, and
/// the honour board is who gets a card and whose photo is waiting for him.
/// There is no delete button anywhere, on purpose.
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _key;
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _key = TextEditingController(
      text: ref.read(dashboardControllerProvider.notifier).key ?? '',
    );
  }

  @override
  void dispose() {
    _tabs.dispose();
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(dashboardControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(Strings.dashboardTitle),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: Strings.dashboardTabStudents),
            Tab(text: Strings.dashboardTabWeek),
            Tab(text: Strings.dashboardTabHonour),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(
              children: [
                TextField(
                  controller: _key,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: Strings.dashboardKeyLabel,
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => ref
                      .read(dashboardControllerProvider.notifier)
                      .open(_key.text),
                  child: const Text(Strings.dashboardOpen),
                ),
                if (state.hasError)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      failureText(state.error),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: const [
                _RosterTab(),
                WeekBoardTab(),
                HonourTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RosterTab extends ConsumerWidget {
  const _RosterTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(dashboardControllerProvider);
    final roster = state.valueOrNull;

    if (roster == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(Strings.dashboardKeyLabel),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Text(
              '${roster.students.length} طالب',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Spacer(),
            Text('${roster.onlineCount} ${Strings.dashboardOnline}'),
          ],
        ),
        const SizedBox(height: 12),
        for (final student in roster.students)
          _RosterRow(
            student: student,
            onResetPin: () => ref
                .read(dashboardControllerProvider.notifier)
                .resetPin(student.studentId),
          ),
        const SizedBox(height: 20),
        Text(
          Strings.dashboardNoDelete,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _RosterRow extends StatelessWidget {
  const _RosterRow({required this.student, required this.onResetPin});

  final RosterStudent student;
  final VoidCallback onResetPin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${student.studentNumber}',
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    student.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(
                    '${Strings.boardGrade} ${student.grade}، '
                    '${student.pinSet ? Strings.dashboardPinSet : Strings.dashboardPinMissing}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              '${student.balance}',
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            IconButton(
              tooltip: Strings.dashboardResetPin,
              onPressed: onResetPin,
              icon: const Icon(Icons.lock_reset, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}
