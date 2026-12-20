import '../../../core/storage/key_value_store.dart';
import '../domain/school_type.dart';

/// The school type on this device, one short string.
///
/// Absent means "not chosen yet", which is what makes the question appear
/// after the first login. It is not a default: guessing a school type would
/// quietly show a child the wrong maths book.
class SchoolTypeStore {
  SchoolTypeStore(this._store);

  static const String _key = 'school.type.v1';

  final KeyValueStore _store;

  SchoolType? read() => SchoolType.fromId(_store.readString(_key));

  Future<void> write(SchoolType type) => _store.writeString(_key, type.id);

  Future<void> clear() => _store.remove(_key);
}
