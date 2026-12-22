import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/l10n/strings.dart';

/// نسخة أرقام الموبايل: تصدير واستيراد أرقام الجهاز كنص JSON.
///
/// الفكرة اللي الطالب لازم يفهمها من أول سطر: رصيده وسجله وترتيبه على
/// السيرفر، فمش محتاج نسخة عشانهم. اللي هنا أرقام الموبايل بس — الإعدادات،
/// الأخطاء المحفوظة، أرقام الجولات، تحدي اليوم، وأفضل حصالة.
///
/// مفيش ملف بيتكتب على الجهاز ولا file picker: النسخة بتتنسخ في الحافظة،
/// والاستعادة بتاخد نفس النص ملزوق. ده بيشتغل على أي موبايل من غير أي package
/// زيادة، وبيخلي الطالب شايف اللي بيتحفظ بالظبط.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  final _import = TextEditingController();
  String _exported = '';
  String _message = '';
  bool _showExport = false;

  @override
  void dispose() {
    _import.dispose();
    super.dispose();
  }

  /// الكود اللي بيفضل مع الجهاز: بيتولد مرة واحدة وبيفضل، عشان الطالب يقدر
  /// يقوله للمدرّس لو حصلت مشكلة.
  String _deviceCode() {
    final store = ref.read(keyValueStoreProvider);
    final existing = store.readString('device_code_v1');
    if (existing != null && existing.isNotEmpty) return existing;
    final random = Random.secure();
    final code = List.generate(6, (_) => random.nextInt(10)).join();
    store.writeString('device_code_v1', code);
    return code;
  }

  /// الأرقام اللي على الموبايل دلوقتي، من غير ما نكتب حاجة.
  ({int mistakes, int rounds}) _localCounts() {
    final store = ref.read(keyValueStoreProvider);
    final mistakes = store.readMap('mistakes_v1') ?? const {};
    final stats = store.readMap('stats_v1') ?? const {};
    return (mistakes: mistakes.length, rounds: stats.length);
  }

  String _export() {
    final store = ref.read(keyValueStoreProvider);
    final data = <String, dynamic>{
      'app': 'exam_night',
      'exported_at': DateTime.now().toIso8601String(),
      'device_code': _deviceCode(),
      'settings': store.readMap('settings_v1') ?? const {},
      'mistakes': store.readMap('mistakes_v1') ?? const {},
      'stats': store.readMap('stats_v1') ?? const {},
      'daily': store.readMap('daily_challenge_v1') ?? const {},
      'best_purse': store.readString('best_purse_v1'),
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  Future<void> _doExport() async {
    final text = _export();
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() {
      _exported = text;
      _message = Strings.backupExported;
    });
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (text.isEmpty || !mounted) return;
    setState(() {
      _import.text = text;
      _message = '';
    });
  }

  Future<void> _doImport() async {
    final raw = _import.text.trim();
    Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) throw const FormatException();
      data = decoded.cast<String, dynamic>();
    } on FormatException {
      setState(() => _message = Strings.backupBadFile);
      return;
    }
    if (data['app'] != 'exam_night') {
      setState(() => _message = Strings.backupBadFile);
      return;
    }

    // الاستعادة بتستبدل أرقام الموبايل، فبنأكد الأول.
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(Strings.backupImport),
        content: const Text(Strings.backupImportAsk),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text(Strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(Strings.backupImportButton),
          ),
        ],
      ),
    );
    if (sure != true) return;

    final store = ref.read(keyValueStoreProvider);
    for (final key in [
      'settings_v1',
      'mistakes_v1',
      'stats_v1',
      'daily_challenge_v1'
    ]) {
      final value = data[key];
      if (value is Map) {
        await store.writeMap(key, value.cast<String, dynamic>());
      }
    }
    final best = data['best_purse'];
    if (best is String && best.isNotEmpty) {
      await store.writeString('best_purse_v1', best);
    }
    if (!mounted) return;
    setState(() => _message = Strings.backupImported);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final counts = _localCounts();
    final empty = counts.mistakes == 0 && counts.rounds == 0;

    return Scaffold(
      appBar: AppBar(title: const Text(Strings.backupTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // السطر اللي بيفهم الطالب إنه مش محتاج نسخة عشان رصيده.
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.cloud_done_rounded,
                      color: theme.colorScheme.tertiary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      Strings.backupNote,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // اللي جوه النسخة دلوقتي، بالأرقام.
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    Strings.backupWhatInside,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  if (empty)
                    Text(Strings.backupEmpty, style: theme.textTheme.bodyMedium)
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Chip(
                          label: Text(
                            '${Strings.backupMistakes}: ${counts.mistakes}',
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        Chip(
                          label: Text(
                            '${Strings.backupRounds}: ${counts.rounds}',
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(Icons.tag_rounded,
                          size: 18, color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(width: 8),
                      Text(
                        '${Strings.backupDeviceCode}: ',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      SelectableText(
                        _deviceCode(),
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    Strings.backupDeviceNote,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: empty ? null : _doExport,
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text(Strings.backupExport),
          ),
          if (_exported.isNotEmpty) ...[
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => setState(() => _showExport = !_showExport),
                icon: Icon(
                  _showExport ? Icons.visibility_off : Icons.visibility,
                  size: 18,
                ),
                label: Text(
                  _showExport ? Strings.backupExportHide : Strings.backupExportShow,
                ),
              ),
            ),
            if (_showExport)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SelectableText(
                  _exported,
                  style: theme.textTheme.bodySmall,
                ),
              ),
          ],
          const SizedBox(height: 24),
          Text(
            Strings.backupImport,
            style: theme.textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _import,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: Strings.backupImportHint,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pasteFromClipboard,
                  icon: const Icon(Icons.content_paste_rounded, size: 18),
                  label: const Text(Strings.backupImportPaste),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _doImport,
                  icon: const Icon(Icons.restore_rounded, size: 18),
                  label: const Text(Strings.backupImportButton),
                ),
              ),
            ],
          ),
          if (_message.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(_message, style: theme.textTheme.bodyMedium),
          ],
        ],
      ),
    );
  }
}
