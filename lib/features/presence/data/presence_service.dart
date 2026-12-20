import 'dart:async';

import '../../../core/supabase/typed_client.dart';
import '../domain/presence_repository.dart';
import '../domain/presence_snapshot.dart';

/// Who is in the room, over functions only.
///
/// This used to open a Realtime presence channel as its fast path. It does not
/// any more: a presence channel carries a student's name and grade to anyone
/// holding the publishable key, which is not a trade worth making for a badge
/// that can lag by half a minute. Both calls below go through the same door as
/// everything else, a function that checks the session token first.
class PresenceService implements PresenceRepository {
  PresenceService({required TypedRpc rpc}) : _rpc = rpc;

  /// How often this app says "I am still here".
  static const Duration heartbeatInterval = Duration(seconds: 30);

  /// The window the server uses to call someone online.
  static const Duration onlineWindow = Duration(seconds: 90);

  final TypedRpc _rpc;
  final StreamController<PresenceSnapshot> _controller =
      StreamController<PresenceSnapshot>.broadcast();

  Timer? _heartbeat;
  String? _token;

  @override
  Stream<PresenceSnapshot> watch({
    required String token,
    required String studentId,
    required String displayName,
    required int grade,
  }) {
    _token = token;
    unawaited(_beatOnce());
    _heartbeat ??= Timer.periodic(heartbeatInterval, (_) => _beatOnce());
    return _controller.stream;
  }

  Future<void> _beatOnce() async {
    final token = _token;
    if (token == null) return;
    try {
      await _rpc.callVoid('student_heartbeat', params: {'p_token': token});
      final rows = await _rpc.call<List<dynamic>>(
        'online_students',
        params: {'p_token': token},
        parse: (data) => (data as List?) ?? const [],
      );
      final online = rows
          .whereType<Map>()
          .map((row) => OnlineStudent.fromJson(row.cast<String, dynamic>()))
          .toList();
      if (!_controller.isClosed) {
        _controller.add(PresenceSnapshot(
          online: online,
          source: PresenceSource.heartbeat,
          updatedAt: DateTime.now(),
        ));
      }
    } catch (_) {
      // Offline. The last snapshot stands; the next tick tries again.
    }
  }

  @override
  Future<void> stop() async {
    _heartbeat?.cancel();
    _heartbeat = null;
    _token = null;
  }

  void dispose() {
    unawaited(stop());
    unawaited(_controller.close());
  }
}
