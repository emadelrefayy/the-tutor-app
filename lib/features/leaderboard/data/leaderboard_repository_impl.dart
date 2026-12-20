import '../domain/leaderboard.dart';
import '../domain/leaderboard_repository.dart';
import 'leaderboard_remote_data_source.dart';

class LeaderboardRepositoryImpl implements LeaderboardRepository {
  LeaderboardRepositoryImpl(this.remote);

  final LeaderboardRemoteDataSource remote;

  @override
  Future<Leaderboard> fetch(String token) async {
    final rows = await remote.fetch(token);
    return Leaderboard.fromRows(rows);
  }
}
