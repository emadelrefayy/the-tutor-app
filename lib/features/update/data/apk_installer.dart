import 'dart:io';

import 'package:open_filex/open_filex.dart';
import 'package:url_launcher/url_launcher.dart';

/// فتح ملف الـAPK عشان الأندرويد ينصّبه.
abstract class ApkInstaller {
  /// بيرجّع true لو شاشة التنصيب فتحت.
  Future<bool> install(File apk);

  /// الخطة البديلة: نفتح لينك التحميل في المتصفح.
  Future<bool> openInBrowser(Uri url);
}

/// بيسلّم الملف للأندرويد عن طريق FileProvider.
///
/// من أندرويد ٧ ممنوع أي تطبيق يقرا ملف من مساحة تطبيق تاني بالمسار العادي،
/// فلازم `content://` بدل `file://`. ده اللي الـFileProvider بيعمله، وده سبب
/// إن التطبيق بيطلب `REQUEST_INSTALL_PACKAGES` في المانيفست.
class OpenFilexInstaller implements ApkInstaller {
  const OpenFilexInstaller();

  @override
  Future<bool> install(File apk) async {
    try {
      if (!await apk.exists()) return false;
      final result = await OpenFilex.open(
        apk.path,
        type: 'application/vnd.android.package-archive',
      );
      return result.type == ResultType.done;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> openInBrowser(Uri url) async {
    try {
      return await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
