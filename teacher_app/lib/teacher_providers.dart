import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/core/supabase/supabase_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/dashboard/data/teacher_remote_data_source.dart';
import 'features/dashboard/data/teacher_repository_impl.dart';
import 'features/dashboard/domain/teacher_repository.dart';

/// What this app needs from the outside world, in one place.
///
/// The teacher app is its own program: it does not import the game's screens,
/// its data sources or its state. It borrows only the Supabase client and the
/// device store, so the two apps can never reach into each other.

/// Overridden in main() with the store opened before the app starts.
final teacherStoreProvider = Provider<KeyValueStore>((ref) {
  throw UnimplementedError('teacherStoreProvider must be overridden in main()');
});

/// The key the dashboard is open with, so the tabs can read the lists that need
/// it. Null until a key works: a wrong key must not put three error cards on
/// screen, it must keep the dashboard on its key field.
final teacherKeyProvider = StateProvider<String?>((ref) => null);

final teacherRepositoryProvider = Provider<TeacherRepository>((ref) {
  return TeacherRepositoryImpl(
    TeacherRemoteDataSource(ref.watch(typedRpcProvider)),
  );
});
