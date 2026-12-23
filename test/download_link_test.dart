// لينك التحميل: مصدر واحد، ومفيش tag أو release ثابت مكتوب في الكود.
//
// العيب اللي التست ده بيمنعه: كان فيه لينكين مختلفين في التطبيق، وواحد منهم
// (كارت الدعوة في الرئيسية) كان بيقدّم نسخة قديمة 0.1.0 والناس بتنزّلها.
import 'dart:io';

import 'package:exam_night/core/l10n/strings.dart';
import 'package:flutter_test/flutter_test.dart';

const String expectedDownloadUrl =
    'https://github.com/emadelrefayy/the-tutor-downloads/releases/latest';

void main() {
  test('رابط التحميل هو المصدر الوحيد', () {
    expect(Strings.downloadUrl, expectedDownloadUrl);
    expect(Strings.shareGameText, contains(expectedDownloadUrl));
    // نص المشاركة ما فيهوش أي لينك تاني.
    expect(expectedDownloadUrl.allMatches(Strings.shareGameText).length, 1);
  });

  test('مفيش tag إصدار ثابت ولا لينك تحميل تاني في lib', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));

    // أي لينك فيه tag ثابت (releases/download/<tag> أو releases/tag/<tag>) ممنوع.
    final fixedTag = RegExp(r'releases/(download|tag)/');
    for (final file in files) {
      final lines = file.readAsLinesSync();
      for (final line in lines) {
        expect(fixedTag.hasMatch(line), isFalse,
            reason: '${file.path}: tag إصدار ثابت في لينك تحميل');
        final code = line.trimLeft().startsWith('//') ? '' : line;
        if (code.contains('github.com/') && code.contains('releases')) {
          expect(code.contains(expectedDownloadUrl), isTrue,
              reason: '${file.path}: لينك تحميل مش هو الثابت');
        }
      }
    }
  });
}
