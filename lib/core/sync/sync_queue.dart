import '../storage/key_value_store.dart';
import 'sync_operation.dart';

/// The outbox. First in, first out, persisted on the device.
class SyncQueue {
  SyncQueue(this._store);

  static const String _key = 'sync_queue.v1';

  /// Give up on an operation after this many failed attempts, so one poisoned
  /// item cannot block the queue forever. The item is kept, not deleted, so it
  /// can be inspected.
  static const int maxAttempts = 12;

  final KeyValueStore _store;

  List<SyncOperation> read() {
    final json = _store.readMap(_key);
    final raw = json?['operations'];
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((item) => SyncOperation.fromJson(item.cast<String, dynamic>()))
        .toList();
  }

  Future<void> _write(List<SyncOperation> operations) {
    return _store.writeMap(_key, {
      'operations': operations.map((operation) => operation.toJson()).toList(),
    });
  }

  Future<SyncOperation> add({
    required String type,
    required Map<String, dynamic> payload,
  }) async {
    final operation = SyncOperation(
      id: SyncOperation.newId(),
      type: type,
      payload: payload,
      createdAt: DateTime.now().toUtc(),
    );
    final operations = read()..add(operation);
    await _write(operations);
    return operation;
  }

  Future<void> remove(String id) async {
    final operations = read()..removeWhere((operation) => operation.id == id);
    await _write(operations);
  }

  Future<void> markFailed(SyncOperation operation, String error) async {
    final operations = read();
    final index = operations.indexWhere((item) => item.id == operation.id);
    if (index < 0) return;
    operations[index] = operations[index].copyWith(
      attempts: operations[index].attempts + 1,
      lastError: error,
    );
    await _write(operations);
  }

  Future<int> length() async => read().length;

  Future<void> clear() => _write([]);
}
