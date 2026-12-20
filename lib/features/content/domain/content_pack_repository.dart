import '../../content/domain/content_pack.dart';

/// The content pack on the device: bundled starter, then whatever the server
/// published, then whatever was last downloaded. Always readable offline.
abstract class ContentPackRepository {
  /// The pack the game should use right now. Never throws: falls back to the
  /// bundled pack, which always ships with the app.
  Future<ContentPack> current();

  /// Tries to bring a newer pack down. Returns true when the pack changed.
  /// Failure is not an error the player needs to see: the old pack still works.
  Future<bool> refresh(String token);
}
