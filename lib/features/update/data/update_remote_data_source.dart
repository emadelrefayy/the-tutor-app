import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/l10n/strings.dart';
import '../domain/app_release.dart';

/// مشكلة في الفحص نفسه (نت أو رد مش 200). التطبيق بيسكت عليها في الفحص
/// الصامت، وبس بيقول للطالب «معرفتش» لو هو اللي داس «افحص».
class UpdateException implements Exception {
  const UpdateException(this.message);
  final String message;
  @override
  String toString() => 'UpdateException: $message';
}

/// منين بنجيب آخر إصدار.
abstract class UpdateRemoteDataSource {
  Future<AppRelease?> fetchLatest();
}

/// بيقرا آخر إصدار منشور من GitHub.
///
/// الريبو `the-tutor-downloads` هو نفسه اللي لينك التحميل بيوصل له، فمصدر
/// واحد للتحديث والتحميل. مفيش مفتاح ولا تسجيل دخول: الـrelease عام.
class GitHubUpdateDataSource implements UpdateRemoteDataSource {
  GitHubUpdateDataSource({
    http.Client? client,
    this.timeout = const Duration(seconds: 12),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;

  /// نفس الريبو اللي في [Strings.downloadUrl]، بس بصيغة API.
  ///
  /// مش مكتوب هنا تاني بالكامل: بنبدّل بس مقدمة اللينك. كده لو الريبو اتغيّر
  /// في مكان واحد، التحميل والفحص بيتغيّروا مع بعض — مفيش مصدرين يختلفوا.
  static String get latestReleaseUrl => Strings.downloadUrl.replaceFirst(
        'https://github.com/',
        'https://api.github.com/repos/',
      );

  @override
  Future<AppRelease?> fetchLatest() async {
    final uri = Uri.parse(latestReleaseUrl);
    http.Response response;
    try {
      response = await _client.get(uri, headers: const {
        'Accept': 'application/vnd.github+json',
      }).timeout(timeout);
    } on TimeoutException {
      throw const UpdateException('الفحص خد وقت أطول من اللازم');
    } catch (error) {
      throw UpdateException('مش قادر يوصل لـGitHub: $error');
    }

    if (response.statusCode != 200) {
      throw UpdateException('GitHub رد بـ${response.statusCode}');
    }

    try {
      return AppRelease.parse(jsonDecode(utf8.decode(response.bodyBytes)));
    } on FormatException {
      throw const UpdateException('رد GitHub مش JSON');
    }
  }
}
