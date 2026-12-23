import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/di/providers.dart';
import '../../../core/l10n/strings.dart';
import '../data/apk_installer.dart';
import '../data/app_version_reader.dart';
import '../data/update_downloader.dart';
import '../data/update_remote_data_source.dart';
import '../data/update_store.dart';
import '../domain/app_release.dart';

/// اللي شاشة التحديث محتاجة تعرفه في أي لحظة.
class UpdateState {
  const UpdateState({
    this.release,
    this.currentName = '',
    this.currentCode = 0,
    this.checking = false,
    this.available = false,
    this.progress,
    this.installing = false,
    this.message,
  });

  /// آخر إصدار عرفناه (من الشبكة أو من الكاش).
  final AppRelease? release;

  /// النسخة اللي على الموبايل، زي `0.3.6+9`.
  final String currentName;
  final int currentCode;

  /// الفحص شغال دلوقتي.
  final bool checking;

  /// فيه نسخة أحدث من اللي عندنا.
  final bool available;

  /// نسبة التنزيل من 0 لـ1، و`null` لما مفيش تنزيل شغال.
  final double? progress;

  /// شاشة التنصيب بتتفتح.
  final bool installing;

  /// رسالة للطالب (فشل فحص أو تنزيل). `null` معناه مفيش حاجة تقال.
  final String? message;

  bool get downloading => progress != null;

  UpdateState copyWith({
    AppRelease? release,
    bool replaceRelease = false,
    String? currentName,
    int? currentCode,
    bool? checking,
    bool? available,
    double? progress,
    bool clearProgress = false,
    bool? installing,
    String? message,
    bool clearMessage = false,
  }) {
    return UpdateState(
      release: replaceRelease ? release : (release ?? this.release),
      currentName: currentName ?? this.currentName,
      currentCode: currentCode ?? this.currentCode,
      checking: checking ?? this.checking,
      available: available ?? this.available,
      progress: clearProgress ? null : (progress ?? this.progress),
      installing: installing ?? this.installing,
      message: clearMessage ? null : (message ?? this.message),
    );
  }
}

/// كل حاجة عن التحديث: الفحص، التنزيل، والتنصيب.
///
/// كل الأجزاء اللي بتكلم الدنيا (GitHub، الملفات، نظام التشغيل) داخلة من بره،
/// عشان التست يقدر يشتغل من غير نت ولا موبايل.
class UpdateController extends StateNotifier<UpdateState> {
  UpdateController({
    required UpdateRemoteDataSource remote,
    required UpdateStore store,
    required UpdateDownloader downloader,
    required AppVersionReader versionReader,
    required ApkInstaller installer,
    required Future<Directory> Function() cacheDir,
    DateTime Function()? now,
  })  : _remote = remote,
        _store = store,
        _downloader = downloader,
        _versionReader = versionReader,
        _installer = installer,
        _cacheDir = cacheDir,
        _now = now ?? DateTime.now,
        super(const UpdateState());

  final UpdateRemoteDataSource _remote;
  final UpdateStore _store;
  final UpdateDownloader _downloader;
  final AppVersionReader _versionReader;
  final ApkInstaller _installer;
  final Future<Directory> Function() _cacheDir;
  final DateTime Function() _now;

  /// آخر ملف نزّلناه، عشان زرار «تنصيب» يلاقيه.
  File? _downloaded;

  Future<void> _readVersion() async {
    if (state.currentCode > 0) return;
    final version = await _versionReader.current();
    state = state.copyWith(
      currentName: version.name,
      currentCode: version.code,
    );
  }

  /// بيعرض آخر إصدار محفوظ على الموبايل من غير شبكة.
  Future<void> loadCache() async {
    await _readVersion();
    _apply(_store.latest);
  }

  /// الفحص الصامت: مرة كل ٢٤ ساعة، ولو النت قطع بيسكت تمامًا.
  ///
  /// الطالب فاتح يلعب، مش فاتح يشوف رسالة خطأ. لو مفيش نت، التطبيق بيكمل
  /// عادي والفحص بيستنى المرة الجاية.
  Future<void> checkIfDue({bool silent = true}) async {
    await loadCache();
    if (!_store.isCheckDue(_now())) return;
    await _check(silent: silent);
  }

  /// الطالب داس «افحص دلوقتي»: بيكلم الشبكة مهما كان.
  Future<void> checkNow() async {
    await loadCache();
    await _check(silent: false);
  }

  Future<void> _check({required bool silent}) async {
    if (state.checking) return;
    state = state.copyWith(checking: true, clearMessage: true);
    try {
      final release = await _remote.fetchLatest();
      await _store.saveCheck(_now(), release);
      _apply(release);
    } catch (_) {
      // الفحص اللي فشل بيتسجل كمان: مفيش نت يعني مش هنحاول مع كل فتحة.
      await _store.markChecked(_now());
      // صامت = مفيش كلام. الطالب لو داس بنفسه، بنقوله إنها مش راضية تجيب.
      if (!silent) {
        state = state.copyWith(message: Strings.updateCheckFailed);
      }
    } finally {
      state = state.copyWith(checking: false);
    }
  }

  void _apply(AppRelease? release) {
    state = state.copyWith(
      release: release,
      replaceRelease: true,
      available: release != null && release.isNewerThan(state.currentCode),
    );
  }

  /// بينزّل الـAPK في كاش التطبيق، وبينادي التقدم كل جزء.
  Future<void> download() async {
    final release = state.release;
    if (release == null || state.downloading) return;
    state = state.copyWith(progress: 0, clearMessage: true);
    try {
      final dir = await _cacheDir();
      final target = File('${dir.path}/the-tutor-${release.versionCode}.apk');
      await _downloader.download(
        Uri.parse(release.downloadUrl),
        target,
        onProgress: (received, total) {
          if (total <= 0) return;
          state = state.copyWith(progress: received / total);
        },
      );
      _downloaded = target;
      state = state.copyWith(clearProgress: true);
    } catch (_) {
      _downloaded = null;
      state = state.copyWith(
        clearProgress: true,
        message: Strings.updateDownloadFailed,
      );
    }
  }

  /// بيفتح شاشة تنصيب الأندرويد. لو مش رضي، بيفتح لينك التحميل في المتصفح.
  Future<void> install() async {
    if (state.installing) return;
    // مش بنمسح رسالة فشل التنزيل هنا: الطالب لسه محتاج يعرف إن الملف مش نزل.
    state = state.copyWith(installing: true);
    try {
      final apk = _downloaded;
      if (apk != null && await _installer.install(apk)) return;
      final opened = await _installer.openInBrowser(Uri.parse(Strings.downloadUrl));
      if (!opened) {
        state = state.copyWith(message: Strings.updateOpenBrowserFailed);
      }
    } finally {
      state = state.copyWith(installing: false);
    }
  }

  /// هل الملف نزل خلاص؟
  bool get hasDownloaded => _downloaded != null;
}

// ============================ البروفايدرز ============================

final updateRemoteProvider = Provider<UpdateRemoteDataSource>((ref) {
  return GitHubUpdateDataSource();
});

final updateDownloaderProvider = Provider<UpdateDownloader>((ref) {
  return HttpUpdateDownloader();
});

final updateStoreProvider = Provider<UpdateStore>((ref) {
  return UpdateStore(ref.watch(keyValueStoreProvider));
});

final appVersionReaderProvider = Provider<AppVersionReader>((ref) {
  return PackageInfoVersionReader();
});

final apkInstallerProvider = Provider<ApkInstaller>((ref) {
  return const OpenFilexInstaller();
});

final updateControllerProvider =
    StateNotifierProvider<UpdateController, UpdateState>((ref) {
  return UpdateController(
    remote: ref.watch(updateRemoteProvider),
    store: ref.watch(updateStoreProvider),
    downloader: ref.watch(updateDownloaderProvider),
    versionReader: ref.watch(appVersionReaderProvider),
    installer: ref.watch(apkInstallerProvider),
    cacheDir: getTemporaryDirectory,
  );
});

/// الفحص الصامت أول ما الطالب يفتح الرئيسية. بيتنادى مرة واحدة.
final silentUpdateCheckProvider = FutureProvider<void>((ref) async {
  await ref.watch(updateControllerProvider.notifier).checkIfDue();
});
