import 'sync_operation.dart';
import 'sync_queue.dart';

/// Handles one kind of queued work. Returns true when the operation is done
/// and can leave the queue.
typedef SyncHandler = Future<bool> Function(SyncOperation operation);

/// Drains the outbox.
///
/// A network failure stops the drain and leaves the rest of the queue in place;
/// a rejected operation (the server said no) is retried a few times and then
/// parked. Nothing is dropped silently.
class SyncProcessor {
  SyncProcessor({required this.queue, required Map<String, SyncHandler> handlers})
      : _handlers = handlers;

  final SyncQueue queue;
  final Map<String, SyncHandler> _handlers;

  bool _running = false;

  /// Runs the queue once. Safe to call from a timer, from a button and from a
  /// connectivity change: overlapping calls are ignored.
  Future<int> drain() async {
    if (_running) return 0;
    _running = true;
    var completed = 0;
    try {
      for (final operation in queue.read()) {
        if (operation.attempts >= SyncQueue.maxAttempts) continue;
        final handler = _handlers[operation.type];
        if (handler == null) {
          await queue.markFailed(operation, 'no handler for ${operation.type}');
          continue;
        }
        try {
          final done = await handler(operation);
          if (done) {
            await queue.remove(operation.id);
            completed++;
          } else {
            await queue.markFailed(operation, 'rejected');
            break;
          }
        } catch (error) {
          await queue.markFailed(operation, error.toString());
          break;
        }
      }
    } finally {
      _running = false;
    }
    return completed;
  }
}
