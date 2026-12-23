import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/bidi_text.dart';
import '../../../core/l10n/strings.dart';
import 'update_controller.dart';

/// كارت «تحديث اللعبة» في الإعدادات.
///
/// كل حاجة بتحصل من هنا: الطالب بيشوف نسخته وآخر نسخة، وبيعرف قبل ما يدوس
/// إن أندرويد هيسأله مرة واحدة يسمح بالتنصيب وإن بياناته مش هتتمسح.
class UpdateCard extends ConsumerWidget {
  const UpdateCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final state = ref.watch(updateControllerProvider);
    final controller = ref.read(updateControllerProvider.notifier);
    final release = state.release;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.system_update_rounded,
                    size: 22, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    Strings.updateTitle,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              Strings.updateNote,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            _Line(
              label: Strings.updateCurrentLabel,
              value: state.currentName.isEmpty ? '…' : state.currentName,
            ),
            if (release != null)
              _Line(
                label: Strings.updateLatestLabel,
                value: release.sizeBytes > 0
                    ? '${release.versionName} · ${Strings.megabytes(release.sizeBytes)}'
                    : release.versionName,
              ),
            const SizedBox(height: 8),
            // أرقام النسخة (0.3.7-10) جوه سطر عربي بتتقلب لو سيبنها Text عادي،
            // فبترسم بمقاطع: العربي زي ما هو، والرقم LTR.
            mathText(
              _statusText(state),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: state.available
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
            // الكلام ده بيظهر قبل الزرار، مش بعده: الطالب لازم يعرف إن أندرويد
            // هيسأله مرة واحدة قبل ما يدوس، مش يتفاجئ بشاشة سماح.
            if (state.available) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded,
                        size: 18, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        Strings.updatePermissionNote,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            // حالة التنزيل: شريط + نص + نسبة، كلهم في نفس العمود جوه الكارت.
            // مفيش ارتفاع ثابت ولا Stack، فالكارت بياخد ارتفاعه الطبيعي والنص
            // بيلف على سطرين لو الشاشة ضيقة بدل ما يتقص.
            if (state.downloading) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: state.progress,
                  minHeight: 8,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      Strings.updateDownloading,
                      style: theme.textTheme.bodySmall,
                      softWrap: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      Strings.updatePercent(
                        ((state.progress ?? 0) * 100).round(),
                      ),
                      style: theme.textTheme.bodySmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ],
            if (state.message != null) ...[
              const SizedBox(height: 10),
              Text(
                state.message!,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: 12),
            _Actions(state: state, controller: controller),
          ],
        ),
      ),
    );
  }

  String _statusText(UpdateState state) {
    if (state.checking) return Strings.updateChecking;
    if (state.available) {
      return Strings.updateAvailableNamed(state.release!.versionName);
    }
    if (state.release != null) return Strings.updateUpToDate;
    return '';
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.state, required this.controller});

  final UpdateState state;
  final UpdateController controller;

  @override
  Widget build(BuildContext context) {
    // فيه ملف نزل خلاص: الزرار بقى «تنصيب».
    if (controller.hasDownloaded) {
      return FilledButton.icon(
        onPressed: state.installing ? null : controller.install,
        icon: const Icon(Icons.install_mobile_rounded),
        label: const Text(Strings.updateInstall),
      );
    }

    if (state.available) {
      return FilledButton.icon(
        onPressed: state.downloading ? null : () => _askThenDownload(context),
        icon: const Icon(Icons.download_rounded),
        label: const Text(Strings.updateDownload),
      );
    }

    return OutlinedButton.icon(
      onPressed: state.checking ? null : controller.checkNow,
      icon: const Icon(Icons.refresh_rounded),
      label: const Text(Strings.updateCheckNow),
    );
  }

  Future<void> _askThenDownload(BuildContext context) async {
    final release = state.release!;
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(Strings.updateConfirmTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(Strings.updateConfirmLead),
            const SizedBox(height: 8),
            // اسم النسخة لوحده، LTR، عشان ما يتقلبش جوه الجملة العربية.
            mathText(
              '${release.versionName} · ${Strings.megabytes(release.sizeBytes)}',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Text(Strings.updateConfirmTail),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(Strings.updateCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(Strings.updateDownload),
          ),
        ],
      ),
    );
    if (go ?? false) await controller.download();
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          mathText(
            value,
            style: theme.textTheme.bodyMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
