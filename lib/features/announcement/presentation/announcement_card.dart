import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_theme.dart';
import 'announcement_controller.dart';

/// إعلان المدرّس في الرئيسية. بيختفي لو مفيش إعلان.
class AnnouncementCard extends ConsumerWidget {
  const AnnouncementCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final announcement = ref.watch(announcementProvider).valueOrNull;
    if (announcement == null) return const SizedBox.shrink();
    final link = announcement.safeLink;

    return Card(
      color: AppTheme.gold.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.campaign_rounded,
                    size: 20, color: AppTheme.gold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    announcement.title,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            if (announcement.body.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(announcement.body, style: theme.textTheme.bodyMedium),
            ],
            if (link != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => launchUrl(
                    Uri.parse(link),
                    mode: LaunchMode.externalApplication,
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text(Strings.announcementOpen),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
