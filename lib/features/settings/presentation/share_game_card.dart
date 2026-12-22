import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/l10n/strings.dart';

/// «شارك اللعبة»: بيبعت جملة قصيرة + لينك التحميل من خلال مشاركة الموبايل
/// نفسها (واتساب، رسايل، أي حاجة). مفيش لينك متولّد هنا — اللينك ثابت في
/// [Strings.shareGameText].
class ShareGameCard extends StatelessWidget {
  const ShareGameCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.primaryContainer,
          child: Icon(
            Icons.share_rounded,
            color: theme.colorScheme.onPrimaryContainer,
          ),
        ),
        title: Text(
          Strings.shareGame,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(Strings.shareGameHint),
        trailing: const Icon(Icons.chevron_left),
        onTap: () => Share.share(Strings.shareGameText),
      ),
    );
  }
}
