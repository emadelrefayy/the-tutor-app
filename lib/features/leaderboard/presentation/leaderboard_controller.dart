import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/errors/app_failure.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/leaderboard.dart';

/// The boards, from one server call. Pull to refresh or call
/// `ref.invalidate(leaderboardProvider)`.
final leaderboardProvider = FutureProvider.autoDispose<Leaderboard>((ref) async {
  final session = ref.watch(currentSessionProvider);
  if (session == null) throw const AppFailure(FailureCode.unauthenticated);
  return ref.watch(leaderboardRepositoryProvider).fetch(session.token);
});

/// Which board the screen is showing: a grade number, or null for overall.
final selectedBoardProvider = StateProvider.autoDispose<int?>((ref) {
  return ref.watch(currentSessionProvider)?.grade;
});
