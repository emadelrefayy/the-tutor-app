import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../domain/content_pack.dart';
import 'content_pack_controller.dart';

/// What content the device is holding, and how old it is. Useful while the
/// question bank is being moved onto the server.
class ContentStatusCard extends ConsumerWidget {
  const ContentStatusCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pack = ref.watch(schoolPackProvider);
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: pack.when(
          loading: () => const LinearProgressIndicator(),
          error: (error, _) => Text('$error'),
          data: (data) => _Body(pack: data, theme: theme),
        ),
      ),
    );
  }
}

/// «نزّل المحتوى الكامل»: زرار + سبب الفشل الحقيقي (لو فشل).
///
/// الزر بيطلب الباكدج من جديد من غير ما يستنى حد. والسبب بيتكتب بالحرف
/// (شبكة / جلسة / سيرفر) عشان ما نقولش «اتأكد من النت» على كل حاجة.
class _DownloadPrompt extends ConsumerWidget {
  const _DownloadPrompt();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final refresh = ref.watch(contentRefreshProvider);
    final error = refresh.hasError ? '${refresh.error}' : '';
    // تقدّم حقيقي: كام سؤال نزل من كام، وآخر دفعة وصلها لو وقف.
    final progress = ref.watch(contentDownloadProgressProvider);
    final stoppedAt = ref.watch(contentDownloadStoppedAtProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: refresh.isLoading
              ? null
              : () {
                  ref.invalidate(contentPackProvider);
                  ref.invalidate(contentRefreshProvider);
                },
          icon: refresh.isLoading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.cloud_download_rounded, size: 18),
          label: Text(
            progress != null
                ? Strings.contentDownloadProgress(progress.done, progress.total)
                : refresh.isLoading
                    ? Strings.contentDownloading
                    : Strings.contentRefreshNow,
          ),
        ),
        if (stoppedAt != null) ...[
          const SizedBox(height: 6),
          Text(
            Strings.contentDownloadStopped(stoppedAt.done, stoppedAt.total),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (error.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'رد السيرفر: $error',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.pack, required this.theme});

  final ContentPack pack;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.inventory_2_outlined, size: 20),
            const SizedBox(width: 8),
            Text(Strings.contentTitle, style: theme.textTheme.titleSmall),
            const Spacer(),
            // رقم نسخة البنك رقم مطوّرين، مش حاجة الطالب يشوفها في لعبة.
            if (kDebugMode)
              Text(
                'v${pack.version}',
                style: theme.textTheme.labelMedium,
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${arabicCount(pack.questions.length, one: 'سؤال', few: 'أسئلة', many: 'سؤال')}، '
          '${arabicCount(pack.subjects.length, one: 'مادة واحدة', two: 'مادتين', few: 'مواد', many: 'مادة')}، '
          // الشخصيات في اللعبة هم المدرسين، فالاسم هنا زي صفحتهم.
          '${arabicCount(pack.characters.length, one: 'مدرّس واحد', two: 'مدرّسين', few: 'مدرّسين', many: 'مدرّس')}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          pack.label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        // The starter pack is a taste, not the bank. Saying so out loud is the
        // difference between "the game is small" and "the game is broken".
        if (!pack.downloaded) ...[
          const SizedBox(height: 10),
          const _DownloadPrompt(),

          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.cloud_off_rounded,
                    size: 18, color: theme.colorScheme.onErrorContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    // رسالة قصيرة للطالب، مش تقرير مطوّرين.
                    Strings.contentNeedsNet,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onErrorContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
