import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/l10n/strings.dart';

/// النسخة الاحتياطية: تصدير واستيراد أرقام الموبايل كنص JSON.
///
/// The old game exported a JSON file and kept a device code. Progress now lives
/// on the server, so this is only the phone's own numbers (settings, mistakes,
/// round totals, the challenge). Export puts the JSON on the clipboard and on
/// screen; import takes the same text back. No file picker and no new package,
/// which keeps it working on every phone.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  final _import = TextEditingController();
  String _exported = '';
  String _message = '';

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
    return Scaffold(
      appBar: AppBar(title: const Text(Strings.backupTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(Strings.backupNote, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 12),
          ListTile(
            leading: const Icon(Icons.tag_rounded),
            title: const Text(Strings.backupDeviceCode),
            subtitle: SelectableText(_deviceCode()),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _doExport,
            icon: const Icon(Icons.upload_file_rounded, size: 18),
            label: const Text(Strings.backupExport),
          ),
          if (_exported.isNotEmpty) ...[
            const SizedBox(height: 12),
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
          const SizedBox(height: 20),
          Text(Strings.backupImport, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          TextField(
            controller: _import,
            minLines: 4,
            maxLines: 8,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: '{"app":"exam_night", ...}',
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _doImport,
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text(Strings.backupImportButton),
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
