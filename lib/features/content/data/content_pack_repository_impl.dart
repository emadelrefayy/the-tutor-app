import '../../../core/config/app_config.dart';
import '../../../core/errors/app_failure.dart';
import '../domain/content_pack.dart';
import '../domain/content_pack_repository.dart';
import 'content_pack_local_store.dart';
import 'content_pack_remote_data_source.dart';

class ContentPackRepositoryImpl implements ContentPackRepository {
  ContentPackRepositoryImpl({
    required this.bundled,
    required this.local,
    required this.remote,
  });

  final ContentPackAssetDataSource bundled;
  final ContentPackLocalStore local;
  final ContentPackRemote remote;

  /// تباعد إعادة المحاولة للدفعة الواحدة: ثانية، ٣، ٧. يعني الدفعة
  /// بتتجرّب ٤ مرات قبل ما نعتبرها فشلت.
  static const List<Duration> retryDelays = [
    Duration(seconds: 1),
    Duration(seconds: 3),
    Duration(seconds: 7),
  ];

  /// مهلة الدفعة الواحدة. الدفعة ~٦٠٠ كيلو وبتاخد ثانية على السيرفر، فـ٤٥
  /// ثانية معناها نت موبايل بطيء جدًا مش انقطاع. من غير المهلة دي الطلب
  /// بيفضل معلّق للأبد والواجهة بتلف من غير ما تعرف تقول إيه.
  static const Duration pageTimeout = Duration(seconds: 45);

  ContentPack? _cached;

  @override
  Future<ContentPack> current({int? grade}) async {
    final existing = _cached;
    if (existing != null && (grade == null || existing.grade == grade)) {
      return existing;
    }

    final downloaded = await local.read();
    if (downloaded != null &&
        downloaded.schemaVersion == AppConfig.contentSchemaVersion &&
        (grade == null || downloaded.grade == grade)) {
      _cached = downloaded;
      return downloaded;
    }

    // Nothing usable on the device: the pack inside the app is the floor, so a
    // first run with no network still opens a playable game.
    final starter = await bundled.load();
    _cached = starter;
    return starter;
  }

  @override
  Future<bool> refresh(
    String token, {
    int? grade,
    void Function(int done, int total)? onProgress,
  }) async {
    final currentPack = await current(grade: grade);
    // A cached pack for another grade is not a reason to skip the download: the
    // student needs their own grade, whatever version the other one was.
    final wrongGrade = grade != null && currentPack.grade != grade;
    final target = grade ?? currentPack.grade ?? 1;
    if (!wrongGrade) {
      final remoteVersion = await remote.version();
      if (remoteVersion <= currentPack.version) return false;
    }

    ContentPack? downloaded;
    try {
      downloaded = await _downloadPaged(token, target, onProgress);
    } on AppFailure catch (failure) {
      // السيرفر لسه ما اتنفّذتش عليه دالة الصفحات؟ نرجّع للنداء القديم
      // بدل ما نقول للطالب إن المحتوى مش راضي ينزل.
      if (!ContentPackRemoteDataSource.isMissingPagedFunction(failure)) rethrow;
      downloaded = null;
    }
    downloaded ??= await remote.fetch(token, target);
    if (downloaded == null) return false;

    await local.write(downloaded);
    await local.clearPartial();
    _cached = ContentPack(
      version: downloaded.version,
      label: downloaded.label,
      schemaVersion: downloaded.schemaVersion,
      publishedAt: downloaded.publishedAt,
      subjects: downloaded.subjects,
      questions: downloaded.questions,
      characters: downloaded.characters,
      grade: downloaded.grade ?? target,
      downloaded: true,
    );
    return true;
  }

  /// بينزّل البنك صفحة صفحة ويرجّع الباكدج كامل، أو null لو السيرفر رجّع
  /// باكدج فاضي.
  ///
  /// كل صفحة بتتحفظ على الجهاز فورًا، فلو النت قطع في النص التحميل بيكمّل من
  /// آخر صفحة نجحت مش من الأول. والمحتوى القديم مش بيتلمس: الملف الأساسي
  /// بيتكتب بس لما كل الصفحات تخلص.
  Future<ContentPack?> _downloadPaged(
    String token,
    int grade,
    void Function(int done, int total)? onProgress,
  ) async {
    final collected = <Question>[];
    ContentPack? header;
    var total = 0;
    var offset = 0;

    // كمّل من الدفعات اللي نزلت قبل كده، لو نفس الصف ونفس شكل البيانات.
    final partial = await local.readPartial();
    if (partial != null &&
        partial.grade == grade &&
        partial.schemaVersion == AppConfig.contentSchemaVersion &&
        partial.questions.isNotEmpty) {
      collected.addAll(partial.questions);
      header = partial;
      offset = collected.length;
    }

    while (true) {
      final page = await _fetchPageWithRetry(token, grade, offset);
      header ??= page.pack;
      total = page.total;
      collected.addAll(page.pack.questions);
      offset = collected.length;
      onProgress?.call(offset, total);

      if (collected.isNotEmpty) {
        await local.writePartial(ContentPack(
          version: header.version,
          label: header.label,
          schemaVersion: header.schemaVersion,
          publishedAt: header.publishedAt,
          subjects: header.subjects,
          questions: List<Question>.unmodifiable(collected),
          characters: header.characters,
          grade: grade,
          downloaded: true,
        ));
      }

      // صفحة فاضية أو خلصنا: مفيش لازمة نكمل.
      if (!page.hasMore || page.pack.questions.isEmpty) break;
    }

    if (collected.isEmpty) return null;
    if (total > 0 && collected.length != total) {
      // عدد مش مطابق معناه فيه صفحة ضاعت في الطريق. بنقولها بالحرف بدل
      // ما نحفظ بنك ناقص من غير ما حد يعرف.
      throw AppFailure(
        FailureCode.server,
        detail: 'pages gave ${collected.length} of $total',
      );
    }
    return ContentPack(
      version: header.version,
      label: header.label,
      schemaVersion: header.schemaVersion,
      publishedAt: header.publishedAt,
      subjects: header.subjects,
      questions: List<Question>.unmodifiable(collected),
      characters: header.characters,
      grade: grade,
      downloaded: true,
    );
  }

  /// صفحة واحدة، بإعادة محاولة. الفشل اللي مش هيتصلح بإعادة المحاولة
  /// (دالة مش موجودة، جلسة باطلة) بيرجع على طول من غير ما نضيّع ١١ ثانية.
  Future<ContentPackPage> _fetchPageWithRetry(
    String token,
    int grade,
    int offset,
  ) async {
    Object? last;
    for (var attempt = 0; attempt <= retryDelays.length; attempt++) {
      try {
        final page = await remote
            .fetchPage(token, grade, offset: offset)
            .timeout(pageTimeout);
        if (page == null) {
          throw const AppFailure(FailureCode.server, detail: 'empty page');
        }
        return page;
      } catch (error) {
        // أي فشل بيتعاد عليه: انقطاع شبكة، مهلة، خطأ سيرفر، أو رد مش مفهوم.
        // اللي مش هيتصلح بإعادة المحاولة بيرجع على طول.
        last = error;
        final fatal = error is AppFailure &&
            (ContentPackRemoteDataSource.isMissingPagedFunction(error) ||
                error.code == FailureCode.unauthenticated ||
                error.code == FailureCode.notConfigured);
        if (fatal || attempt == retryDelays.length) rethrow;
        await Future<void>.delayed(retryDelays[attempt]);
      }
    }
    throw last!;
  }
}
