// Guards the rule that cost us a release APK: a build value that arrives empty
// must never replace the backend the app ships with.
//
// The CI workflow runs `flutter build apk --release` with
// `--dart-define=SUPABASE_URL=""` and `--dart-define=SUPABASE_ANON_KEY=""`.
// A define with an empty value is still a define, so
// `String.fromEnvironment(..., defaultValue: ...)` returns '' and the app
// starts with no backend at all.

import 'dart:io';

import 'package:exam_night/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('an empty build value never wins', () {
    test('empty falls back', () {
      expect(AppConfig.buildValueOr('', AppConfig.defaultUrl),
          AppConfig.defaultUrl);
      expect(AppConfig.buildValueOr('', AppConfig.defaultAnonKey),
          AppConfig.defaultAnonKey);
    });

    test('only spaces falls back too', () {
      expect(AppConfig.buildValueOr('   ', AppConfig.defaultUrl),
          AppConfig.defaultUrl);
    });

    test('a real value still wins', () {
      expect(
        AppConfig.buildValueOr('https://other.supabase.co', AppConfig.defaultUrl),
        'https://other.supabase.co',
      );
    });
  });

  group('with no usable define the app is configured', () {
    test('the shipped backend is used', () {
      // Tests run without --dart-define, which is the same situation as the CI
      // build passing empty values.
      expect(AppConfig.supabaseUrl, AppConfig.defaultUrl);
      expect(AppConfig.supabaseAnonKey, AppConfig.defaultAnonKey);
      expect(AppConfig.isConfigured, isTrue);
      expect(AppConfig.supabaseUrl, startsWith('https://'));
    });
  });

  group('the release manifest', () {
    test('asks for the internet permission', () {
      // Flutter only puts INTERNET in the debug and profile manifests, so a
      // release APK without this line in the main one has no network at all.
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(
        manifest.contains('android.permission.INTERNET'),
        isTrue,
        reason: 'android/app/src/main/AndroidManifest.xml must declare '
            'android.permission.INTERNET, otherwise the release APK cannot '
            'reach the server',
      );
    });
  });
}
