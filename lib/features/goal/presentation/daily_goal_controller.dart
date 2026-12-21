import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/daily_goal_remote_data_source.dart';
import '../domain/daily_goal.dart';

/// Today's points for the signed-in student.
///
/// It watches the session, so a different student on a shared classroom phone
/// sees their own day, never the one left on screen.
final dailyGoalProvider = FutureProvider<DailyGoal?>((ref) async {
  final session = ref.watch(currentSessionProvider);
  if (session == null) return null;
  return DailyGoalRemoteDataSource(ref.watch(typedRpcProvider))
      .fetch(session.token);
});
