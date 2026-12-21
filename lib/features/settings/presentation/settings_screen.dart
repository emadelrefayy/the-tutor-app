import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/di/providers.dart';
import '../../../core/l10n/strings.dart';
import '../../backup/presentation/backup_screen.dart';
import '../../content/presentation/grade_screen.dart';
import '../../content/presentation/content_pack_controller.dart';
import '../../stats/presentation/stats_controller.dart';
import 'sound.dart';

/// الإعدادات: الصوت، السنة الدراسية، إعادة الضبط، وعن اللعبة.
///
/// The old game had these in a settings panel, and the home header had a button
/// for it. Everything here is a phone-side setting; the grade is the server's.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late bool _sound = ref.read(settingsStoreProvider).soundOn;
  late Set<String> _locked = ref.read(settingsStoreProvider).lockedSubjects;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pack = ref.watch(schoolPackProvider).valueOrNull;
    final mistakes = ref.watch(mistakeStoreProvider).read().length;
    final subjects = pack?.subjects ?? const [];
    final locked = _locked;

    return Scaffold(
      appBar: AppBar(title: const Text(Strings.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SwitchListTile(
            value: _sound,
            onChanged: (on) async {
              await ref.read(settingsStoreProvider).setSound(on);
              setState(() => _sound = on);
              // نغمة على طول، عشان الطالب يسمع اللي اختاره.
              if (on) playAnswerTone(soundOn: true, correct: true);
            },
            secondary: Icon(
              _sound ? Icons.volume_up_rounded : Icons.volume_off_rounded,
            ),
            title: const Text(Strings.settingsSound),
            subtitle: const Text(Strings.settingsSoundNote),
          ),
          const Divider(),
          // ألوان الشاشة: لايت / دارك / تلقائي. بيتحفظ مع إعدادات الطالب.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Icon(theme.brightness == Brightness.dark
                    ? Icons.dark_mode_rounded
                    : Icons.light_mode_rounded),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        Strings.settingsTheme,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        Strings.settingsThemeNote,
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.light,
                  label: Text(Strings.settingsThemeLight),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.dark,
                  label: Text(Strings.settingsThemeDark),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.system,
                  label: Text(Strings.settingsThemeAuto),
                ),
              ],
              selected: {ref.watch(themeModeProvider)},
              showSelectedIcon: false,
              onSelectionChanged: (selection) =>
                  ref.read(themeModeProvider.notifier).set(selection.first),
            ),
          ),
          const Divider(),
          // المواد في الجولات: المادة المقفولة مابتدخلش في الجولات ولا السلم.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              Strings.settingsSubjects,
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              Strings.settingsSubjectsNote,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          for (final subject in subjects)
            SwitchListTile(
              value: !locked.contains(subject.id),
              onChanged: (on) async {
                await ref
                    .read(settingsStoreProvider)
                    .setLocked(subject.id, !on);
                setState(() =>
                    _locked = ref.read(settingsStoreProvider).lockedSubjects);
              },
              title: Text(subject.name),
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.cloud_done_outlined),
            title: const Text(Strings.settingsSaveSafe),
            subtitle: const Text(Strings.settingsSaveSafeNote),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.school_outlined),
            title: const Text(Strings.settingsGrade),
            subtitle: const Text(Strings.settingsGradeNote),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const GradeScreen()),
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.backup_outlined),
            title: const Text(Strings.settingsBackup),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const BackupScreen()),
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: const Text(Strings.settingsReset),
            subtitle: Text(
              mistakes == 0
                  ? Strings.settingsResetNote
                  : '${Strings.settingsResetNote} · ${Strings.reportSavedMistakes}: $mistakes',
            ),
            onTap: () => _reset(context),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text(Strings.settingsAbout),
            subtitle: Text(Strings.settingsAboutNote),
            onTap: () => showAboutDialog(
              context: context,
              applicationName: Strings.appName,
              applicationVersion: AppConfig.appVersion,
              applicationIcon: const Icon(Icons.auto_stories_rounded, size: 36),
              children: [
                const Text(Strings.settingsAboutBody),
                const SizedBox(height: 8),
                Text(
                  '${Strings.settingsContent}: ${pack?.questions.length ?? 0}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.tag_rounded),
            title: const Text(Strings.settingsVersion),
            subtitle: Text(AppConfig.appVersion),
          ),
        ],
      ),
    );
  }

  /// إعادة الضبط: بتمسح اللي على الموبايل بس — الأخطاء، أرقام الجولات، تحدي
  /// اليوم، وأفضل حصالة. النقاط والسجل على السيرفر مابيتلمسوش.
  Future<void> _reset(BuildContext context) async {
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
    await store.remove(StatsStoreKeys.stats);
    await store.remove(StatsStoreKeys.daily);
    await store.remove(StatsStoreKeys.purse);
    // الأرقام اللي في الذاكرة بترجع من جديد.
    ref.invalidate(statsControllerProvider);
    ref.invalidate(dailyStoreProvider);
    ref.invalidate(purseHistoryProvider);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text(Strings.settingsResetDone)),
    );
    setState(() {});
  }
}

/// The keys the phone keeps the numbers under, in one place so a reset can
/// clear exactly them and nothing else.
class StatsStoreKeys {
  const StatsStoreKeys._();

  static const String stats = 'stats_v1';
  static const String daily = 'daily_challenge_v1';
  static const String purse = 'best_purse_v1';
}
