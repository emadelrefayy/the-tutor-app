import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/config/app_config.dart';

/// النسخة اللي شغالة على الموبايل دلوقتي.
class AppVersion {
  const AppVersion(this.name, this.code);

  final String name;
  final int code;

  /// `0.3.6+9` → اسم `0.3.6+9` ورقم 9.
  static AppVersion? parse(String raw) {
    final text = raw.trim();
    final code = int.tryParse(text.split('+').last);
    if (code == null) return null;
    return AppVersion(text, code);
  }
}

/// منين بنعرف رقم النسخة اللي على الموبايل.
abstract class AppVersionReader {
  Future<AppVersion> current();
}

/// بيقريها من نظام الأندرويد نفسه.
///
/// ده الرقم الحقيقي المثبَّت، مش رقم مكتوب في الكود. لو الحاجة دي وقعت لأي
/// سبب، بنرجع لرقم `pubspec.yaml` المكتوب في [AppConfig.appVersion] عشان
/// التطبيق ما يقفش عشان رقم.
class PackageInfoVersionReader implements AppVersionReader {
  @override
  Future<AppVersion> current() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final code = int.tryParse(info.buildNumber);
      if (code != null && code > 0) {
        return AppVersion('${info.version}+${info.buildNumber}', code);
      }
    } catch (_) {
      // بنكمل على الرقم المكتوب في الكود.
    }
    return AppVersion.parse(AppConfig.appVersion) ??
        const AppVersion('0.0.0+0', 0);
  }
}
