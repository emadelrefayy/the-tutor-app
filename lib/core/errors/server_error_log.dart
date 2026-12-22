// أخطاء السيرفر: للطفل جملة واحدة قصيرة، وللمطوّر التفاصيل كاملة.
//
// الطالب مش المفروض يشوف `AppFailure(FailureCode.network)` ولا مسار ملف من
// `supabase_flutter`. بنعرض له جملة عربية واحدة، وبنطبع التفاصيل في الكونسول
// بعلامة `SERVER_ERROR:` وبنحتفظ بآخر ٢٠ خطأ في [appLastErrors] للمراجعة.
import 'package:flutter/foundation.dart';

/// آخر أخطاء السيرفر (الأحدث في الآخر) — للتشخيص، مش للعرض.
final List<String> appLastErrors = <String>[];

const int _keep = 20;

/// يسجّل تفاصيل الخطأ للمطوّر ويرجّع جملة عربية قصيرة للطالب.
String logServerError(Object error, {StackTrace? stack}) {
  final detail = error.toString();
  debugPrint('SERVER_ERROR: $detail');
  if (stack != null && kDebugMode) debugPrint('SERVER_ERROR_STACK: $stack');
  appLastErrors.add(detail);
  if (appLastErrors.length > _keep) {
    appLastErrors.removeRange(0, appLastErrors.length - _keep);
  }
  return userServerMessage(error);
}

/// جملة واحدة للطالب حسب نوع الفشل — من غير أي تفاصيل تقنية.
String userServerMessage(Object error) {
  final text = error.toString().toLowerCase();
  if (text.contains('network') ||
      text.contains('socket') ||
      text.contains('timeout') ||
      text.contains('connection')) {
    return 'مش قادر أوصل للسيرفر. اتأكد من النت وجرّب تاني.';
  }
  if (text.contains('unauthenticated') || text.contains('jwt')) {
    return 'جلستك خلصت. سجّل دخول تاني وجرّب.';
  }
  return 'حصلت مشكلة عندنا. جرّب تاني بعد شوية.';
}
