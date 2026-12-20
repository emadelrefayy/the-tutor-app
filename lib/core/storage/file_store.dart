import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Whole JSON documents on the device, used for the content pack.
///
/// Files, not preferences: a pack is megabytes and preferences are rewritten in
/// full on every write.
class FileStore {
  FileStore({Directory? directory}) : _directory = directory;

  Directory? _directory;

  Future<Directory> _root() async {
    final existing = _directory;
    if (existing != null) return existing;
    final documents = await getApplicationDocumentsDirectory();
    final root = Directory('${documents.path}/exam_night');
    if (!root.existsSync()) root.createSync(recursive: true);
    _directory = root;
    return root;
  }

  Future<Map<String, dynamic>?> readJson(String name) async {
    final file = File('${(await _root()).path}/$name');
    if (!file.existsSync()) return null;
    try {
      final decoded = jsonDecode(await file.readAsString());
      return decoded is Map ? decoded.cast<String, dynamic>() : null;
    } on FormatException {
      return null;
    }
  }

  /// Writes through a temporary file, so a kill mid-write cannot leave a
  /// half-written pack behind: the old one stays until the new one is complete.
  Future<void> writeJson(String name, Map<String, dynamic> value) async {
    final root = await _root();
    final temporary = File('${root.path}/$name.tmp');
    final target = File('${root.path}/$name');
    await temporary.writeAsString(jsonEncode(value), flush: true);
    await temporary.rename(target.path);
  }

  Future<void> delete(String name) async {
    final file = File('${(await _root()).path}/$name');
    if (file.existsSync()) await file.delete();
  }

  Future<bool> exists(String name) async {
    return File('${(await _root()).path}/$name').existsSync();
  }
}
