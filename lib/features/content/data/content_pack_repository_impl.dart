import '../../../core/config/app_config.dart';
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
  final ContentPackRemoteDataSource remote;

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
  Future<bool> refresh(String token, {int? grade}) async {
    final currentPack = await current(grade: grade);
    // A cached pack for another grade is not a reason to skip the download: the
    // student needs their own grade, whatever version the other one was.
    final wrongGrade = grade != null && currentPack.grade != grade;
    if (!wrongGrade) {
      final remoteVersion = await remote.version();
      if (remoteVersion <= currentPack.version) return false;
    }

    final downloaded = await remote.fetch(token, grade ?? currentPack.grade ?? 1);
    if (downloaded == null) return false;
    await local.write(downloaded);
    _cached = ContentPack(
      version: downloaded.version,
      label: downloaded.label,
      schemaVersion: downloaded.schemaVersion,
      publishedAt: downloaded.publishedAt,
      subjects: downloaded.subjects,
      questions: downloaded.questions,
      characters: downloaded.characters,
      grade: downloaded.grade ?? grade,
      downloaded: true,
    );
    return true;
  }
}
