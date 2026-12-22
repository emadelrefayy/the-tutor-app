import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../core/storage/file_store.dart';
import '../domain/content_pack.dart';

/// The pack that ships inside the app. It is what makes a fresh install
/// playable with no network at all.
class ContentPackAssetDataSource {
  static const String assetPath = 'assets/content/content_pack.json';

  Future<ContentPack> load() async {
    final raw = await rootBundle.loadString(assetPath);
    final json = jsonDecode(raw);
    if (json is! Map) throw const FormatException('bundled pack is not an object');
    return ContentPack.fromJson(json.cast<String, dynamic>());
  }
}

/// The pack downloaded from the server, kept as a file.
class ContentPackLocalStore {
  ContentPackLocalStore(this._files);

  static const String fileName = 'content_pack.json';

  /// الملف المؤقت اللي بيتكتب بعد كل دفعة. لو التحميل قطع في النص، الدفعات
  /// اللي نزلت بتفضل على الجهاز والتحميل بيكمّل من عندها مش من الأول.
  static const String partialFileName = 'content_pack.partial.json';

  final FileStore _files;

  Future<ContentPack?> read() async {
    final json = await _files.readJson(fileName);
    if (json == null) return null;
    try {
      return ContentPack.fromJson(json);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<void> write(ContentPack pack) => _files.writeJson(fileName, pack.toJson());

  /// الدفعات اللي نزلت لحد دلوقتي (مش باكدج كامل لسه).
  Future<ContentPack?> readPartial() async {
    final json = await _files.readJson(partialFileName);
    if (json == null) return null;
    try {
      return ContentPack.fromJson(json);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<void> writePartial(ContentPack pack) =>
      _files.writeJson(partialFileName, pack.toJson());

  Future<void> clearPartial() => _files.delete(partialFileName);
}
