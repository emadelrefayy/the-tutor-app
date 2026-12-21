import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:teacher_app/teacher_providers.dart';
import 'package:exam_night/core/l10n/failure_text.dart';
import 'package:exam_night/core/l10n/strings.dart';
import '../domain/honour_entry_row.dart';
import 'dashboard_controller.dart';

/// The honour board, from his side.
///
/// A photo has two gates and this screen keeps them apart: the guardian's
/// consent is recorded first, and his own approval comes after a photo arrives.
/// Approving here is what puts a child's photo on the board, so the button says
/// what it does and the rejection keeps a reason.
class HonourTab extends ConsumerStatefulWidget {
  const HonourTab({super.key});

  @override
  ConsumerState<HonourTab> createState() => _HonourTabState();
}

class _HonourTabState extends ConsumerState<HonourTab> {
  final TextEditingController _achievement = TextEditingController();
  String? _studentId;
  bool _busy = false;

  @override
  void dispose() {
    _achievement.dispose();
    super.dispose();
  }

  String? get _key => ref.read(teacherKeyProvider);

  Future<void> _run(Future<void> Function(String key) action) async {
    final key = _key;
    if (key == null) return;
    setState(() => _busy = true);
    try {
      await action(key);
      ref.invalidate(teacherHonourEntriesProvider);
      ref.invalidate(teacherWeekBoardProvider);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failureText(error))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askText({
    required String title,
    required String hint,
    bool required = false,
  }) async {
    final controller = TextEditingController();
    final answer = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 2,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(Strings.dashboardCancel),
          ),
          FilledButton(
            onPressed: () {
              final text = controller.text.trim();
              if (required && text.isEmpty) return;
              Navigator.of(context).pop(text);
            },
            child: const Text(Strings.dashboardConfirm),
          ),
        ],
      ),
    );
    controller.dispose();
    return answer;
  }

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(teacherHonourEntriesProvider);
    final week = ref.watch(teacherWeekBoardProvider);
    final theme = Theme.of(context);

    return entries.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(failureText(error)),
        ),
      ),
      data: (rows) {
        final pending = rows.where((row) => row.awaitingReview).toList();
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              Strings.dashboardHonourPending,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            if (pending.isEmpty)
              Text(
                Strings.dashboardHonourNothingPending,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            for (final entry in pending)
              _EntryCard(
                entry: entry,
                busy: _busy,
                onApprove: () => _run((key) => ref
                    .read(teacherRepositoryProvider)
                    .reviewHonourPhoto(
                      teacherKey: key,
                      entryId: entry.entryId,
                      approve: true,
                    )),
                onReject: () async {
                  final reason = await _askText(
                    title: Strings.dashboardReject,
                    hint: Strings.dashboardRejectReason,
                  );
                  if (reason == null) return;
                  await _run((key) => ref
                      .read(teacherRepositoryProvider)
                      .reviewHonourPhoto(
                        teacherKey: key,
                        entryId: entry.entryId,
                        approve: false,
                        reason: reason,
                      ));
                },
              ),
            const SizedBox(height: 20),
            Text(
              Strings.dashboardHonourAll,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            if (rows.isEmpty) Text(Strings.dashboardHonourEmpty),
            for (final entry in rows.where((row) => !row.awaitingReview))
              _EntryCard(
                entry: entry,
                busy: _busy,
                onConsent: entry.hasConsent
                    ? null
                    : () async {
                        final reference = await _askText(
                          title: Strings.dashboardConsent,
                          hint: Strings.dashboardConsentHint,
                          required: true,
                        );
                        if (reference == null) return;
                        await _run((key) => ref
                            .read(teacherRepositoryProvider)
                            .recordConsent(
                              teacherKey: key,
                              entryId: entry.entryId,
                              reference: reference,
                            ));
                      },
              ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      Strings.dashboardGrant,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 12),
                    week.maybeWhen(
                      data: (students) => DropdownButtonFormField<String>(
                        initialValue: _studentId,
                        decoration: const InputDecoration(
                          labelText: Strings.dashboardGrantPick,
                        ),
                        items: [
                          for (final student in students)
                            DropdownMenuItem(
                              value: student.studentId,
                              child: Text(
                                '${student.displayName}، '
                                '${Strings.boardGrade} ${student.grade}',
                              ),
                            ),
                        ],
                        onChanged: (value) => setState(() => _studentId = value),
                      ),
                      orElse: () => const SizedBox.shrink(),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _achievement,
                      decoration: const InputDecoration(
                        labelText: Strings.dashboardGrantHint,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _busy || _studentId == null
                          ? null
                          : () async {
                              final text = _achievement.text.trim();
                              if (text.isEmpty) return;
                              await _run((key) => ref
                                  .read(teacherRepositoryProvider)
                                  .grantHonour(
                                    teacherKey: key,
                                    studentId: _studentId!,
                                    achievement: text,
                                  ));
                              _achievement.clear();
                            },
                      child: const Text(Strings.dashboardGrant),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.entry,
    required this.busy,
    this.onApprove,
    this.onReject,
    this.onConsent,
  });

  final HonourEntryRow entry;
  final bool busy;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final VoidCallback? onConsent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    entry.displayName,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(_statusText(entry.photoStatus)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(entry.achievement, style: theme.textTheme.bodyMedium),
            if (!entry.hasConsent) ...[
              const SizedBox(height: 4),
              Text(
                Strings.dashboardNoConsent,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.error),
              ),
            ],
            if (entry.rejectReason != null && entry.rejectReason!.isNotEmpty)
              Text(
                '${Strings.dashboardReject}: ${entry.rejectReason}',
                style: theme.textTheme.bodySmall,
              ),
            if (onApprove != null || onReject != null || onConsent != null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  if (onConsent != null)
                    OutlinedButton(
                      onPressed: busy ? null : onConsent,
                      child: const Text(Strings.dashboardConsent),
                    ),
                  if (onApprove != null)
                    FilledButton(
                      onPressed: busy ? null : onApprove,
                      child: const Text(Strings.dashboardApprove),
                    ),
                  if (onReject != null)
                    OutlinedButton(
                      onPressed: busy ? null : onReject,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.colorScheme.error,
                        side: BorderSide(color: theme.colorScheme.error),
                      ),
                      child: const Text(Strings.dashboardReject),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _statusText(String status) {
    switch (status) {
      case 'pending':
        return Strings.dashboardPhotoPending;
      case 'approved':
        return Strings.dashboardPhotoApproved;
      case 'rejected':
        return Strings.dashboardPhotoRejected;
      case 'withdrawn':
        return Strings.dashboardPhotoWithdrawn;
      default:
        return Strings.dashboardPhotoNone;
    }
  }
}
