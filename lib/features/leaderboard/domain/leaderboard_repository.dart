import '../../leaderboard/domain/leaderboard.dart';

/// Boards: one per grade plus one overall, from a single server call.
abstract class LeaderboardRepository {
  Future<Leaderboard> fetch(String token);
}
