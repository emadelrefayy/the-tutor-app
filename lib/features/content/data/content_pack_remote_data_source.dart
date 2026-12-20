import '../../../core/config/app_config.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/supabase/typed_client.dart';
import '../domain/content_pack.dart';

class ContentPackRemoteDataSource {
  ContentPackRemoteDataSource({required TypedRpc rpc}) : _rpc = rpc;

  final TypedRpc _rpc;

  /// Cheap check before downloading megabytes: the live pack's version.
  ///
  /// This used to read the `content_packs` row directly. It is a function now,
  /// like every other read in the app: no table in the schema is reachable
  /// with the publishable key, so there is one shape of access to audit.
  Future<int> version() async {
    final data = await guardServerCall(() => _rpc.call<Object?>(
          'pack_version',
          parse: (data) => data,
        ));
    if (data is! Map) return 0;
    final version = data['version'];
    return version is num ? version.toInt() : 0;
  }

  /// One grade's questions, plus the subjects and characters, as one document.
  ///
  /// One grade, not the whole bank: all 30,002 questions in a single call runs
  /// past the API's statement timeout, which is how every phone ended up stuck
  /// on the starter pack. A grade is about 600 KB and answers in under two
  /// seconds.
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
