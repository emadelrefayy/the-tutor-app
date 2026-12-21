import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/strings.dart';

/// «شارك اللعبة مع أصحابك» — بيبعت رابط التحميل على واتساب.
///
/// The old game had the same card and sent the APK link. The link here is the
/// release asset on the repo; when the repo goes private this needs a public
/// download page, and that is recorded in `docs/known-gaps.md`.
class InviteCard extends StatelessWidget {
  const InviteCard({super.key, required this.downloadUrl});

  final String downloadUrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              Strings.inviteTitle,
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              Strings.inviteNote,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => launchUrl(
                Uri.parse('https://wa.me/?text=${Uri.encodeComponent(
                  '${Strings.inviteMessage}\n$downloadUrl',
                )}'),
                mode: LaunchMode.externalApplication,
              ),
              icon: const Icon(Icons.ios_share_rounded, size: 18),
              label: const Text(Strings.inviteSend),
            ),
          ],
        ),
      ),
    );
  }
}
