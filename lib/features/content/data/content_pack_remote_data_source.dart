import '../../../core/config/app_config.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/supabase/typed_client.dart';
import '../domain/content_pack.dart';
import '../domain/content_pack_repository.dart';

/// كل نداءات المحتوى على السيرفر.
class ContentPackRemoteDataSource implements ContentPackRemote {
  ContentPackRemoteDataSource({required TypedRpc rpc}) : _rpc = rpc;

  final TypedRpc _rpc;

  /// عدد الأسئلة في الدفعة الواحدة. ١٠٠٠ سؤال ≈ ٧٠٠ كيلو على الشبكة.
  static const int pageSize = 1000;

  /// هل الخطأ معناه إن دالة الصفحات مش موجودة على السيرفر لسه؟
  ///
  /// لو كده، المستودع بيرجع للنداء القديم بدل ما يقف. ده اللي بيخلّي
  /// النسخة الجديدة تشتغل قبل ما عماد ينفّذ ملف الـSQL.
  static bool isMissingPagedFunction(AppFailure failure) {
    if (failure.code != FailureCode.server) return false;
    final detail = (failure.detail ?? '').toLowerCase();
    return detail.contains('could not find the function') ||
        detail.contains('pgrst202') ||
        detail.contains('content_pack_page');
  }

  /// فحص رخيص قبل تنزيل ميجابايتات: رقم نسخة الباكدج اللي على السيرفر.
  @override
  Future<int> version() async {
    final data = await guardServerCall(() => _rpc.call<Object?>(
          'pack_version',
          parse: (data) => data,
        ));
    if (data is! Map) return 0;
    final version = data['version'];
    return version is num ? version.toInt() : 0;
  }

  /// دفعة واحدة من بنك الصف.
  @override
  Future<ContentPackPage?> fetchPage(
    String token,
    int grade, {
    required int offset,
    int limit = pageSize,
  }) async {
    final data = await guardServerCall(() => _rpc.call<Object?>(
          'content_pack_page',
          params: {
            'p_token': token,
            'p_schema_version': AppConfig.contentSchemaVersion,
            'p_grade': grade,
            'p_offset': offset,
            'p_limit': limit,
          },
          parse: (data) => data,
        ));
    if (data is! Map) return null;
    final map = data.cast<String, dynamic>();
    final pack = ContentPack.fromJson(map);
    final total = map['total'] is num
        ? (map['total'] as num).toInt()
        : pack.questions.length;
    return ContentPackPage(
      pack: pack,
      total: total,
      offset: offset,
      limit: limit,
      hasMore: map['has_more'] == true,
    );
  }

  /// صف واحد كامل في رد واحد.
  ///
  /// النداء القديم، وبيفضل شغال. التطبيق بيستخدمه بس لو دالة الصفحات مش
  /// موجودة على السيرفر.
  @override
  Future<ContentPack?> fetch(String token, int grade) async {
    final data = await guardServerCall(() => _rpc.call<Object?>(
          'content_pack',
          params: {
            'p_token': token,
            'p_schema_version': AppConfig.contentSchemaVersion,
            'p_grade': grade,
          },
          parse: (data) => data,
        ));
    if (data is! Map) return null;
    final pack = ContentPack.fromJson(data.cast<String, dynamic>());
    if (pack.schemaVersion != AppConfig.contentSchemaVersion) return null;
    return pack;
  }
}
