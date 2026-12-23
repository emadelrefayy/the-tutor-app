import 'dart:io';

import 'package:http/http.dart' as http;

import 'update_remote_data_source.dart';

/// تنزيل ملف الـAPK نفسه.
abstract class UpdateDownloader {
  /// بينزّل [url] في [target]، وبينادي [onProgress] بعد كل جزء.
  Future<void> download(
    Uri url,
    File target, {
    void Function(int received, int total)? onProgress,
  });
}

/// تنزيل بالجزء، عشان الشريط يتحرك بدل ما الشاشة تقف ساكتة دقيقة.
class HttpUpdateDownloader implements UpdateDownloader {
  HttpUpdateDownloader({
    http.Client? client,
    this.timeout = const Duration(minutes: 5),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;

  @override
  Future<void> download(
    Uri url,
    File target, {
    void Function(int received, int total)? onProgress,
  }) async {
    http.StreamedResponse response;
    try {
      response = await _client.send(http.Request('GET', url)).timeout(timeout);
    } catch (error) {
      throw UpdateException('التنزيل مش بدأ: $error');
    }
    if (response.statusCode != 200) {
      throw UpdateException('التنزيل رد بـ${response.statusCode}');
    }

    final total = response.contentLength ?? 0;
    var received = 0;
    final sink = target.openWrite();
    try {
      await for (final chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(received, total);
      }
      await sink.flush();
    } finally {
      await sink.close();
    }

    // ملف ناقص مش هيتنصّب، وأحسن من إن الطالب يشوف رسالة غريبة من الأندرويد.
    if (total > 0 && received < total) {
      throw UpdateException('الملف نزل ناقص ($received من $total)');
    }
  }
}
