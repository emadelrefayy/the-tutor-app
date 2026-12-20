import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/presence_snapshot.dart';

/// Who is online, from Realtime when it is up and from the heartbeat when not.
final presenceProvider =
    StreamProvider.autoDispose<PresenceSnapshot>((ref) {
  final session = ref.watch(currentSessionProvider);
  if (session == null) {
    return Stream<PresenceSnapshot>.value(const PresenceSnapshot.empty());
  }
  final repository = ref.watch(presenceRepositoryProvider);
  ref.onDispose(repository.stop);
  return repository.watch(
    token: session.token,
    studentId: session.studentId,
    displayName: session.displayName,
    grade: session.grade,
  );
});
