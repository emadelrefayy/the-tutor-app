/// نسخة واحدة من اللعبة زي ما هي مكتوبة على GitHub Releases.
///
/// الرقم اللي بيحدد «فيه تحديث ولا لأ» هو `versionCode` (اللي بعد علامة + في
/// `pubspec.yaml`) مش الاسم، لأن 0.3.10 و 0.3.9 اسمهم بيتقري بالعكس. الأندرويد
/// نفسه بيقارن بالأرقام دي، فلازم إحنا كمان نقارن بيها.
class AppRelease {
  const AppRelease({
    required this.versionName,
    required this.versionCode,
    required this.downloadUrl,
    required this.sizeBytes,
    this.notes = '',
  });

  /// الاسم اللي بيتعرض للطالب، زي `0.3.6+9`.
  final String versionName;

  /// الرقم اللي بنقارن بيه: 9 في `0.3.6+9`.
  final int versionCode;

  /// لينك ملف الـAPK نفسه (مش صفحة الريبو).
  final String downloadUrl;

  /// حجم الملف بالبايت، عشان نقول للطالب بينزّل قد إيه.
  final int sizeBytes;

  /// كلام الإصدار اللي عماد كتبه في الـrelease.
  final String notes;

  /// بيقرا رد GitHub. بيرجّع `null` لو الرد مش مفهوم.
  ///
  /// مش بيرمي استثناء: رد غريب معناه «مش عارف فيه تحديث» — والتطبيق بيسكت،
  /// مش بيزعّج الطالب برسالة خطأ في وشه وهو فاتح يلعب.
  static AppRelease? parse(Object? data) {
    if (data is! Map) return null;

    final tag = data['tag_name']?.toString().trim() ?? '';
    final code = versionCodeFromTag(tag);
    if (code == null) return null;

    final assets = data['assets'];
    if (assets is! List) return null;

    // أول ملف بآخر اسمه .apk. الـrelease فيه كمان ملفات نصية، بنعديها.
    for (final asset in assets) {
      if (asset is! Map) continue;
      final name = asset['name']?.toString().toLowerCase() ?? '';
      final url = asset['browser_download_url']?.toString() ?? '';
      if (!name.endsWith('.apk') || url.isEmpty) continue;
      final size = asset['size'];
      return AppRelease(
        versionName: tag.replaceFirst(RegExp(r'^[vV]'), ''),
        versionCode: code,
        downloadUrl: url,
        sizeBytes: size is int ? size : 0,
        notes: data['body']?.toString() ?? '',
      );
    }
    return null;
  }

  /// رقم النسخة من الـtag: `v0.3.6-9` و `v0.3.6+9` و `0.3.6+9` كلهم 9.
  ///
  /// GitHub مش بيقبل علامة + في اسم الـtag، فالإصدارات اللي بتتعمل من الريبو
  /// بتطلع `v0.3.6-9`. الاتنين لازم يتقروا.
  static int? versionCodeFromTag(String tag) {
    final match =
        RegExp(r'^[vV]?(\d+)\.(\d+)\.(\d+)[+\-](\d+)$').firstMatch(tag.trim());
    if (match == null) return null;
    return int.tryParse(match.group(4)!);
  }

  /// للكاش على الموبايل.
  Map<String, dynamic> toMap() => {
        'version_name': versionName,
        'version_code': versionCode,
        'download_url': downloadUrl,
        'size_bytes': sizeBytes,
        'notes': notes,
      };

  static AppRelease? fromMap(Map<String, dynamic>? map) {
    if (map == null) return null;
    final code = map['version_code'];
    final url = map['download_url']?.toString() ?? '';
    if (code is! int || url.isEmpty) return null;
    final size = map['size_bytes'];
    return AppRelease(
      versionName: map['version_name']?.toString() ?? '$code',
      versionCode: code,
      downloadUrl: url,
      sizeBytes: size is int ? size : 0,
      notes: map['notes']?.toString() ?? '',
    );
  }

  /// هل النسخة اللي على السيرفر أحدث من اللي على الموبايل؟
  bool isNewerThan(int currentCode) => versionCode > currentCode;
}
