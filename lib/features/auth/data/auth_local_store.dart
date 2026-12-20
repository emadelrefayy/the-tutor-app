import '../../../core/storage/key_value_store.dart';
import '../domain/student_session.dart';

class AuthLocalStore {
  AuthLocalStore(this._store);

  static const String _sessionKey = 'session.v1';

  final KeyValueStore _store;

  StudentSession? read() {
    final json = _store.readMap(_sessionKey);
    if (json == null) return null;
    try {
      return StudentSession.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(StudentSession session) {
    return _store.writeMap(_sessionKey, session.toJson());
  }

  Future<void> clear() => _store.remove(_sessionKey);
}
