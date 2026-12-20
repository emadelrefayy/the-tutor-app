import 'presence_snapshot.dart';

/// Who is in the room.
///
/// One source only: a heartbeat the app writes every 30 seconds, and the list
/// the server keeps from those beats. No Realtime channel, because a channel
/// would hand a student's name to anyone with the publishable key.
abstract class PresenceRepository {
  /// Starts watching. Emits a new snapshot whenever the answer changes.
  Stream<PresenceSnapshot> watch({required String token, required String studentId,
      required String displayName, required int grade});

  Future<void> stop();
}
