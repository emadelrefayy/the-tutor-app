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
  Future<ContentPack> current() async {
    final existing = _cached;
    if (existing != null) return existing;

    final downloaded = await local.read();
    if (downloaded != null &&
        downloaded.schemaVersion == AppConfig.contentSchemaVersion) {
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
  Future<bool> refresh(String token) async {
    final currentPack = await current();
    final remoteVersion = await remote.version();
    if (remoteVersion <= currentPack.version) return false;

    final downloaded = await remote.fetch(token);
    if (downloaded == null) return false;
    await local.write(downloaded);
    _cached = downloaded;
    return true;
  }
}
