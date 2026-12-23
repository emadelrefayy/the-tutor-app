// تحديث اللعبة من جوه التطبيق.
//
// العيوب اللي التستات دي بتمنعها:
//  ١. مقارنة النسخ بالاسم بدل رقم البناء (0.3.10 أصغر من 0.3.9 بالاسم).
//  ٢. الفحص الصامت يزعّج الطالب برسالة خطأ لما النت يقطع.
//  ٣. الكلام عن سماح الأندرويد يظهر بعد ما الطالب يدوس، مش قبله.
//  ٤. ملف نزل ناقص يتحاول يتنصّب.
import 'dart:io';

import 'package:exam_night/core/l10n/strings.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/features/update/data/apk_installer.dart';
import 'package:exam_night/features/update/data/app_version_reader.dart';
import 'package:exam_night/features/update/data/update_downloader.dart';
import 'package:exam_night/features/update/data/update_remote_data_source.dart';
import 'package:exam_night/features/update/data/update_store.dart';
import 'package:exam_night/features/update/domain/app_release.dart';
import 'package:exam_night/features/update/presentation/update_banner.dart';
import 'package:exam_night/features/update/presentation/update_card.dart';
import 'package:exam_night/features/update/presentation/update_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ============================ بدائل الشبكة والجهاز ============================

class FakeRemote implements UpdateRemoteDataSource {
  FakeRemote({this.release, this.error});

  AppRelease? release;
  Object? error;
  int calls = 0;

  @override
  Future<AppRelease?> fetchLatest() async {
    calls++;
    if (error != null) throw error!;
    return release;
  }
}

class FakeDownloader implements UpdateDownloader {
  int calls = 0;
  bool fail = false;
  bool shortFile = false;

  @override
  Future<void> download(
    Uri url,
    File target, {
    void Function(int received, int total)? onProgress,
  }) async {
    calls++;
    if (fail) throw const UpdateException('مفيش نت');
    onProgress?.call(40, 100);
    onProgress?.call(100, 100);
    await target.writeAsBytes(List<int>.filled(shortFile ? 2 : 8, 7));
    if (shortFile) throw const UpdateException('الملف ناقص');
  }
}

class FakeVersionReader implements AppVersionReader {
  FakeVersionReader(this.code);
  final int code;

  @override
  Future<AppVersion> current() async => AppVersion('0.3.6+$code', code);
}

class FakeInstaller implements ApkInstaller {
  int installs = 0;
  int browsers = 0;
  bool installWorks = true;

  @override
  Future<bool> install(File apk) async {
    installs++;
    return installWorks;
  }

  @override
  Future<bool> openInBrowser(Uri url) async {
    browsers++;
    return true;
  }
}

AppRelease release(int code) => AppRelease(
      versionName: '0.3.7+$code',
      versionCode: code,
      downloadUrl: 'https://github.com/x/y/releases/download/v$code/app.apk',
      sizeBytes: 18 * 1024 * 1024,
    );

void main() {
  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('update_test');
  });

  tearDown(() async {
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  Future<UpdateController> controller({
    FakeRemote? remote,
    FakeDownloader? downloader,
    FakeInstaller? installer,
    int currentCode = 9,
    DateTime Function()? now,
    KeyValueStore? store,
  }) async {
    final kv = store ?? await KeyValueStore.open();
    return UpdateController(
      remote: remote ?? FakeRemote(),
      store: UpdateStore(kv),
      downloader: downloader ?? FakeDownloader(),
      versionReader: FakeVersionReader(currentCode),
      installer: installer ?? FakeInstaller(),
      cacheDir: () async => tempDir,
      now: now,
    );
  }

  // ------------------------------ قراءة الإصدار ------------------------------

  group('قراءة الإصدار من GitHub', () {
    test('رقم البناء بيتقرا من tag بـ- ومن tag بـ+', () {
      expect(AppRelease.versionCodeFromTag('v0.3.6-9'), 9);
      expect(AppRelease.versionCodeFromTag('v0.3.6+9'), 9);
      expect(AppRelease.versionCodeFromTag('0.3.6+9'), 9);
      expect(AppRelease.versionCodeFromTag('v1.2.3-12'), 12);
      // اللي مش فيه رقم بناء مش إصدار نقدر نقارنه.
      expect(AppRelease.versionCodeFromTag('v0.3.6'), isNull);
      expect(AppRelease.versionCodeFromTag('latest'), isNull);
      expect(AppRelease.versionCodeFromTag(''), isNull);
    });

    test('رد GitHub الحقيقي بيتقري: tag وملف APK', () {
      final parsed = AppRelease.parse({
        'tag_name': 'v0.3.7-10',
        'name': 'ذا تيوتور 0.3.7+10',
        'body': 'إصلاح الأسئلة الكتابية',
        'assets': [
          {
            'name': 'notes.txt',
            'size': 120,
            'browser_download_url': 'https://example.com/notes.txt',
          },
          {
            'name': 'the-tutor-0.3.7+10.apk',
            'size': 20000000,
            'browser_download_url': 'https://example.com/app.apk',
          },
        ],
      });

      expect(parsed, isNotNull);
      expect(parsed!.versionCode, 10);
      expect(parsed.versionName, '0.3.7-10');
      expect(parsed.downloadUrl, 'https://example.com/app.apk');
      expect(parsed.sizeBytes, 20000000);
      expect(parsed.notes, contains('إصلاح'));
    });

    test('رد مش مفهوم بيرجّع null ومش بيرمي', () {
      // مفيش ملف APK في الـrelease.
      expect(
        AppRelease.parse({
          'tag_name': 'v0.3.7-10',
          'assets': [
            {'name': 'readme.txt', 'browser_download_url': 'https://e.com/r.txt'},
          ],
        }),
        isNull,
      );
      // tag مش فيه رقم بناء.
      expect(
        AppRelease.parse({
          'tag_name': 'v0.3.7',
          'assets': [
            {'name': 'a.apk', 'browser_download_url': 'https://e.com/a.apk'},
          ],
        }),
        isNull,
      );
      expect(AppRelease.parse(null), isNull);
      expect(AppRelease.parse('مش خريطة'), isNull);
      expect(AppRelease.parse({'tag_name': 'v0.3.7-10'}), isNull);
    });

    test('لينك الـAPI هو نفسه ريبو التحميل', () {
      expect(
        GitHubUpdateDataSource.latestReleaseUrl,
        'https://api.github.com/repos/emadelrefayy/the-tutor-downloads/releases/latest',
      );
    });

    test('المقارنة بالرقم مش بالاسم', () {
      expect(release(10).isNewerThan(9), isTrue);
      expect(release(9).isNewerThan(9), isFalse);
      expect(release(8).isNewerThan(9), isFalse);
      // وده سبب إننا مش بنقارن بالاسم: '0.3.10+10' اسمه أكبر من '0.3.9+9'
      // في نظر الأندرويد (رقم 10 > 9)، لكن النص بيقول العكس (1 أصغر من 9).
      expect('0.3.10+10'.compareTo('0.3.9+9'), lessThan(0));
      expect(const AppRelease(
        versionName: '0.3.10+10',
        versionCode: 10,
        downloadUrl: 'https://e.com/a.apk',
        sizeBytes: 0,
      ).isNewerThan(9), isTrue);
    });

    test('الكاش بيرجع نفس الإصدار', () {
      final original = release(12);
      final back = AppRelease.fromMap(original.toMap());
      expect(back, isNotNull);
      expect(back!.versionCode, 12);
      expect(back.downloadUrl, original.downloadUrl);
      expect(back.sizeBytes, original.sizeBytes);
    });
  });

  // ------------------------------ الكاش والفحص ------------------------------

  group('الكاش ومواعيد الفحص', () {
    test('الفحص مستحق أول مرة، وبعدين بعد ٢٤ ساعة', () async {
      final store = UpdateStore(await KeyValueStore.open());
      final start = DateTime.utc(2026, 12, 23, 12);

      expect(store.isCheckDue(start), isTrue);

      await store.saveCheck(start, release(10));
      expect(store.isCheckDue(start.add(const Duration(hours: 1))), isFalse);
      expect(store.isCheckDue(start.add(const Duration(hours: 23))), isFalse);
      expect(store.isCheckDue(start.add(const Duration(hours: 24))), isTrue);
      expect(store.latest?.versionCode, 10);
    });

    test('الكاش طازة ٦ ساعات', () async {
      final store = UpdateStore(await KeyValueStore.open());
      final start = DateTime.utc(2026, 12, 23, 12);
      await store.saveCheck(start, release(10));

      expect(store.isCacheFresh(start.add(const Duration(hours: 5))), isTrue);
      expect(store.isCacheFresh(start.add(const Duration(hours: 7))), isFalse);
    });
  });

  // ------------------------------ سلوك الكنترولر ------------------------------

  group('الفحص', () {
    test('نسخة أحدث: بيظهر إن فيه تحديث', () async {
      final remote = FakeRemote(release: release(10));
      final c = await controller(remote: remote);
      await c.checkNow();

      expect(remote.calls, 1);
      expect(c.state.available, isTrue);
      expect(c.state.release?.versionCode, 10);
      expect(c.state.currentName, '0.3.6+9');
      expect(c.state.message, isNull);
    });

    test('نفس النسخة أو أقدم: مفيش تحديث ومفيش كلام', () async {
      for (final code in [9, 8]) {
        final c = await controller(remote: FakeRemote(release: release(code)));
        await c.checkNow();
        expect(c.state.available, isFalse);
        expect(c.state.message, isNull);
      }
    });

    test('النت قطع في فحص صامت: مفيش رسالة ولا استثناء', () async {
      final remote = FakeRemote(error: const UpdateException('مفيش نت'));
      final c = await controller(remote: remote);
      await c.checkIfDue();

      expect(c.state.available, isFalse);
      expect(c.state.message, isNull);
      expect(c.state.checking, isFalse);
    });

    test('رد غريب: بيسكت ومش بيقول فيه تحديث', () async {
      final c = await controller(remote: FakeRemote(release: null));
      await c.checkIfDue();
      expect(c.state.available, isFalse);
      expect(c.state.message, isNull);
    });

    test('الطالب داس بنفسه والفشل: بيقول له', () async {
      final c = await controller(remote: FakeRemote(error: const UpdateException('x')));
      await c.checkNow();
      expect(c.state.message, Strings.updateCheckFailed);
    });

    test('الفحص الصامت مرة واحدة كل ٢٤ ساعة حتى لو فشل', () async {
      final remote = FakeRemote(error: const UpdateException('مفيش نت'));
      final c = await controller(remote: remote);

      await c.checkIfDue();
      await c.checkIfDue();
      await c.checkIfDue();
      expect(remote.calls, 1);
    });

    test('الكاش بيظهر على طول من غير شبكة', () async {
      final kv = await KeyValueStore.open();
      await UpdateStore(kv).saveCheck(DateTime.now(), release(11));

      final remote = FakeRemote(release: release(11));
      final c = await controller(remote: remote, store: kv);
      await c.loadCache();

      expect(remote.calls, 0);
      expect(c.state.available, isTrue);
      expect(c.state.release?.versionCode, 11);
    });
  });

  group('التنزيل والتنصيب', () {
    test('التنزيل بيمشي وبعدين زرار التنصيب بيفتح الشاشة', () async {
      final downloader = FakeDownloader();
      final installer = FakeInstaller();
      final c = await controller(
        remote: FakeRemote(release: release(10)),
        downloader: downloader,
        installer: installer,
      );
      await c.checkNow();
      await c.download();

      expect(downloader.calls, 1);
      expect(c.state.progress, isNull);
      expect(c.hasDownloaded, isTrue);
      final file = File('${tempDir.path}/the-tutor-10.apk');
      expect(file.existsSync(), isTrue);

      await c.install();
      expect(installer.installs, 1);
      expect(installer.browsers, 0);
    });

    test('لو التنصيب مش رضي، بيفتح لينك التحميل في المتصفح', () async {
      final installer = FakeInstaller()..installWorks = false;
      final c = await controller(
        remote: FakeRemote(release: release(10)),
        installer: installer,
      );
      await c.checkNow();
      await c.download();
      await c.install();

      expect(installer.installs, 1);
      expect(installer.browsers, 1);
      expect(c.state.message, isNull);
    });

    test('ملف ناقص مش بيتنصّب وبيقول للطالب', () async {
      final downloader = FakeDownloader()..shortFile = true;
      final installer = FakeInstaller();
      final c = await controller(
        remote: FakeRemote(release: release(10)),
        downloader: downloader,
        installer: installer,
      );
      await c.checkNow();
      await c.download();

      expect(c.hasDownloaded, isFalse);
      expect(c.state.message, Strings.updateDownloadFailed);
      expect(installer.installs, 0);
    });

    test('فشل التنزيل: رسالة واضحة ومفيش تنصيب', () async {
      final downloader = FakeDownloader()..fail = true;
      final installer = FakeInstaller();
      final c = await controller(
        remote: FakeRemote(release: release(10)),
        downloader: downloader,
        installer: installer,
      );
      await c.checkNow();
      await c.download();
      await c.install();

      expect(c.state.message, Strings.updateDownloadFailed);
      expect(installer.installs, 0);
      // الخطة البديلة بتفتح المتصفح، عشان الطالب ما يقفش.
      expect(installer.browsers, 1);
    });
  });

  // ------------------------------ الشاشات ------------------------------

  group('الشاشة', () {
    Future<void> pump(WidgetTester tester, UpdateController c, Widget child) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [updateControllerProvider.overrideWith((ref) => c)],
          child: MaterialApp(
            theme: ThemeData(useMaterial3: true),
            home: Scaffold(body: SingleChildScrollView(child: child)),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('كارت الإعدادات بيقول الكلام عن السماح قبل الزرار',
        (tester) async {
      final c = await controller(remote: FakeRemote(release: release(10)));
      await c.checkNow();
      await pump(tester, c, const UpdateCard());

      // النسختين ظاهرين.
      expect(find.text('0.3.6+9'), findsOneWidget);
      expect(find.textContaining('0.3.7+10'), findsWidgets);
      // الكلام المهم قبل أي دوس.
      expect(find.text(Strings.updatePermissionNote), findsOneWidget);
      expect(find.text(Strings.updateDownload), findsOneWidget);
      // مفيش «إنت على آخر نسخة» وهو مش على آخر نسخة.
      expect(find.text(Strings.updateUpToDate), findsNothing);
    });

    testWidgets('لما مفيش تحديث: مفيش زرار تنزيل ولا كلام سماح', (tester) async {
      final c = await controller(remote: FakeRemote(release: release(9)));
      await c.checkNow();
      await pump(tester, c, const UpdateCard());

      expect(find.text(Strings.updateUpToDate), findsOneWidget);
      expect(find.text(Strings.updatePermissionNote), findsNothing);
      expect(find.text(Strings.updateCheckNow), findsOneWidget);
    });

    testWidgets('شريط الرئيسية مخفي لما مفيش تحديث', (tester) async {
      final c = await controller(remote: FakeRemote(release: release(9)));
      await c.checkNow();
      await pump(tester, c, const UpdateBanner());

      expect(find.text(Strings.updateBannerTitle), findsNothing);
    });

    testWidgets('شريط الرئيسية بيظهر لما فيه تحديث', (tester) async {
      final c = await controller(remote: FakeRemote(release: release(10)));
      await c.checkNow();
      await pump(tester, c, const UpdateBanner());

      expect(find.text(Strings.updateBannerTitle), findsOneWidget);
      expect(find.text(Strings.updateBannerBody), findsOneWidget);
    });
  });
}
