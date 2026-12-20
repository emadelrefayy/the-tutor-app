import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/core/sync/sync_operation.dart';
import 'package:exam_night/core/sync/sync_processor.dart';
import 'package:exam_night/core/sync/sync_queue.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<SyncQueue> freshQueue() async {
    SharedPreferences.setMockInitialValues({});
    return SyncQueue(await KeyValueStore.open());
  }

  test('an operation is written to the device before anything is attempted',
      () async {
    final queue = await freshQueue();
    await queue.add(type: 'balance.set', payload: {'grade': 3, 'balance': 950});

    // A new instance reads the same device storage: the queue survives a kill.
    final reopened = SyncQueue(await KeyValueStore.open());
    final operations = reopened.read();

    expect(operations, hasLength(1));
    expect(operations.single.type, 'balance.set');
    expect(operations.single.payload['balance'], 950);
    expect(operations.single.attempts, 0);
  });

  test('a drain sends what it can and leaves the rest queued', () async {
    final queue = await freshQueue();
    await queue.add(type: 'balance.set', payload: {'grade': 1, 'balance': 100});
    await queue.add(type: 'balance.set', payload: {'grade': 1, 'balance': 200});

    var calls = 0;
    final processor = SyncProcessor(
      queue: queue,
      handlers: {
        'balance.set': (SyncOperation operation) async {
          calls++;
          return true;
        },
      },
    );

    final completed = await processor.drain();

    expect(completed, 2);
    expect(calls, 2);
    expect(queue.read(), isEmpty);
  });

  test('a network failure stops the drain and keeps the work', () async {
    final queue = await freshQueue();
    await queue.add(type: 'balance.set', payload: {'grade': 1, 'balance': 100});
    await queue.add(type: 'balance.set', payload: {'grade': 1, 'balance': 200});

    final processor = SyncProcessor(
      queue: queue,
      handlers: {
        'balance.set': (operation) async => throw Exception('no network'),
      },
    );

    await processor.drain();
    final remaining = queue.read();

    expect(remaining, hasLength(2));
    expect(remaining.first.attempts, 1);
    expect(remaining.first.lastError, contains('no network'));
  });

  test('a rejected operation is retried, then parked', () async {
    final queue = await freshQueue();
    await queue.add(type: 'balance.set', payload: {'grade': 1, 'balance': 1});

    final processor = SyncProcessor(
      queue: queue,
      handlers: {'balance.set': (operation) async => false},
    );

    for (var i = 0; i < SyncQueue.maxAttempts; i++) {
      await processor.drain();
    }

    final remaining = queue.read();
    expect(remaining, hasLength(1));
    expect(remaining.single.attempts, greaterThanOrEqualTo(SyncQueue.maxAttempts));
  });

  test('an operation with no handler is not dropped silently', () async {
    final queue = await freshQueue();
    await queue.add(type: 'unknown.thing', payload: const {});

    final processor = SyncProcessor(queue: queue, handlers: const {});
    await processor.drain();

    expect(queue.read().single.lastError, contains('no handler'));
  });
}
