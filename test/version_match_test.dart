// الرقم في `pubspec.yaml` والرقم اللي التطبيق بيقوله لازم يفضلوا واحد.
//
// قبل كده كانوا مكانين منفصلين بلا أي رابط: الفلترة بتاعة التحديث بتقارن
// بالرقم اللي جوه `AppConfig.appVersion`، ولو pubspec اتغيّر لوحده التطبيق
// بيقول عن نفسه رقم قديم ويفتكر إن فيه تحديث أحدث منه.
import 'dart:io';

import 'package:exam_night/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('رقم الإصدار في pubspec زي اللي جوه التطبيق', () {
    final pubspec = File('pubspec.yaml').readAsLinesSync();
    final line = pubspec.firstWhere((l) => l.startsWith('version:'));
    final fromPubspec = line.split(':')[1].trim();
    expect(
      AppConfig.appVersion,
      fromPubspec,
      reason: 'الرقم في lib/core/config/app_config.dart لازم يطابق pubspec.yaml',
    );
  });
}
