import '../../../core/storage/key_value_store.dart';
import '../domain/announcement.dart';

/// آخر إعلان وصل، محفوظ على الموبايل عشان يظهر لو النت قطع.
class AnnouncementStore {
  AnnouncementStore(this._store);

  final KeyValueStore _store;

  static const String key = 'announcement_v1';

  Announcement? read() {
    final raw = _store.readMap(key);
    if (raw == null || raw.isEmpty) return null;
    final announcement = Announcement.fromJson(raw);
    return announcement.title.isEmpty ? null : announcement;
  }

  Future<void> write(Announcement announcement) =>
      _store.writeMap(key, announcement.toJson());
}
