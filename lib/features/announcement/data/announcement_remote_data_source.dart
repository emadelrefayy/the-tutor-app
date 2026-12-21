import '../../../core/supabase/supabase_providers.dart';
import '../../../core/supabase/typed_client.dart';
import '../domain/announcement.dart';

/// Reads the announcement from the server. No token: it is the same for
/// everyone, and a student who has not signed in yet can still read it.
class AnnouncementRemoteDataSource {
  AnnouncementRemoteDataSource(this._rpc);

  final TypedRpc _rpc;

  Future<Announcement?> fetch() async {
    final data = await guardServerCall(() => _rpc.call<Object?>(
          'announcement',
          params: const {},
          parse: (data) => data,
        ));
    if (data is! Map) return null;
    final announcement = Announcement.fromJson(data.cast<String, dynamic>());
    return announcement.title.isEmpty ? null : announcement;
  }
}
