import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/announcement/data/announcement_store.dart';
import '../../features/auth/data/auth_local_store.dart';
import '../../features/auth/data/auth_remote_data_source.dart';
import '../../features/auth/data/auth_repository_impl.dart';
import '../../features/auth/domain/auth_repository.dart';
import '../../features/balance/data/balance_local_store.dart';
import '../../features/balance/data/purse_history.dart';
import '../../features/balance/data/balance_remote_data_source.dart';
import '../../features/balance/data/balance_repository_impl.dart';
import '../../features/balance/domain/balance_repository.dart';
import '../../features/characters/data/character_repository_impl.dart';
import '../../features/characters/presentation/character_intro.dart';
import '../../features/characters/domain/character_repository.dart';
import '../../features/content/data/content_pack_local_store.dart';
import '../../features/daily/data/daily_store.dart';
import '../../features/settings/data/settings_store.dart';
import '../../features/stats/data/stats_store.dart';
import '../../features/content/data/content_pack_remote_data_source.dart';
import '../../features/content/data/content_pack_repository_impl.dart';
import '../../features/content/domain/content_pack_repository.dart';
import '../../features/leaderboard/data/leaderboard_remote_data_source.dart';
import '../../features/leaderboard/data/leaderboard_repository_impl.dart';
import '../../features/leaderboard/domain/leaderboard_repository.dart';
import '../../features/play/data/attempt_remote_data_source.dart';
import '../../features/play/domain/attempt_outcome.dart';
import '../../features/presence/data/presence_service.dart';
import '../../features/presence/domain/presence_repository.dart';
import '../storage/file_store.dart';
import '../../features/mistakes/data/mistake_store.dart';
import '../storage/key_value_store.dart';
import '../sync/sync_queue.dart';
import '../supabase/supabase_providers.dart';

/// One place that wires data sources to repositories.
///
/// Screens and controllers depend on the abstract repositories below, so a
/// fake can replace any of them in a test by overriding a single provider.

/// Overridden in main() with the instance opened before the app starts.
final keyValueStoreProvider = Provider<KeyValueStore>((ref) {
  throw UnimplementedError('keyValueStoreProvider must be overridden in main()');
});

final fileStoreProvider = Provider<FileStore>((ref) => FileStore());

final syncQueueProvider = Provider<SyncQueue>((ref) {
  return SyncQueue(ref.watch(keyValueStoreProvider));
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(
    local: AuthLocalStore(ref.watch(keyValueStoreProvider)),
    remote: AuthRemoteDataSource(ref.watch(typedRpcProvider)),
  );
});

/// Where a round sends its answers. One provider, so a test can stand in for
/// the network without a server.
final attemptSubmitterProvider = Provider<AttemptSubmitter>((ref) {
  return AttemptRemoteDataSource(ref.watch(typedRpcProvider));
});

final contentPackRepositoryProvider = Provider<ContentPackRepository>((ref) {
  return ContentPackRepositoryImpl(
    bundled: ContentPackAssetDataSource(),
    local: ContentPackLocalStore(ref.watch(fileStoreProvider)),
    remote: ContentPackRemoteDataSource(rpc: ref.watch(typedRpcProvider)),
  );
});

/// The last announcement the phone saw, for the offline banner.
final announcementStoreProvider = Provider<AnnouncementStore>((ref) {
  return AnnouncementStore(ref.watch(keyValueStoreProvider));
});

/// Which characters were introduced to this student already.
final characterIntroProvider = Provider<CharacterIntro>((ref) {
  return CharacterIntro(ref.watch(keyValueStoreProvider));
});

/// Settings kept on this phone (sound on or off).
/// وضع الألوان اللي الطالب اختاره. بيتقري من الإعدادات المحفوظة، وكل ما
/// يتغير بيتحفظ ويرسم التطبيق من جديد.
final themeModeProvider = StateNotifierProvider<ThemeModeController, ThemeMode>(
  (ref) => ThemeModeController(ref.watch(settingsStoreProvider)),
);

class ThemeModeController extends StateNotifier<ThemeMode> {
  ThemeModeController(this._store) : super(_read(_store));

  final SettingsStore _store;

  static ThemeMode _read(SettingsStore store) => switch (store.themeMode) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await _store.setThemeMode(switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'auto',
    });
  }
}

final settingsStoreProvider = Provider<SettingsStore>((ref) {
  return SettingsStore(ref.watch(keyValueStoreProvider));
});

/// Round totals kept on this phone (last purse, best purse, rounds).
final statsStoreProvider = Provider<StatsStore>((ref) {
  return StatsStore(ref.watch(keyValueStoreProvider));
});

/// Today's challenge record, kept on this phone.
final dailyStoreProvider = Provider<DailyStore>((ref) {
  return DailyStore(ref.watch(keyValueStoreProvider));
});

/// The highest purse this phone has seen, for "أفضل حصالة".
final purseHistoryProvider = Provider<PurseHistory>((ref) {
  return PurseHistory(ref.watch(keyValueStoreProvider));
});

/// Wrong answers kept on this phone, for "راجع أخطائي".
final mistakeStoreProvider = Provider<MistakeStore>((ref) {
  return MistakeStore(ref.watch(keyValueStoreProvider));
});

final characterRepositoryProvider = Provider<CharacterRepository>((ref) {
  return CharacterRepositoryImpl(ref.watch(contentPackRepositoryProvider));
});

final balanceRepositoryProvider = Provider<BalanceRepository>((ref) {
  return BalanceRepositoryImpl(
    local: BalanceLocalStore(ref.watch(keyValueStoreProvider)),
    remote: BalanceRemoteDataSource(ref.watch(typedRpcProvider)),
    queue: ref.watch(syncQueueProvider),
  );
});

final leaderboardRepositoryProvider = Provider<LeaderboardRepository>((ref) {
  return LeaderboardRepositoryImpl(
    LeaderboardRemoteDataSource(ref.watch(typedRpcProvider)),
  );
});


final presenceRepositoryProvider = Provider<PresenceRepository>((ref) {
  final service = PresenceService(rpc: ref.watch(typedRpcProvider));
  ref.onDispose(service.dispose);
  return service;
});
