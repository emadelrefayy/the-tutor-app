import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../data/school_type_store.dart';
import '../domain/school_type.dart';

final schoolTypeStoreProvider = Provider<SchoolTypeStore>((ref) {
  return SchoolTypeStore(ref.watch(keyValueStoreProvider));
});

/// The student's school type, or null until they choose.
class SchoolTypeController extends StateNotifier<AsyncValue<SchoolType?>> {
  SchoolTypeController(this._ref) : super(const AsyncValue.loading()) {
    // SharedPreferences is already open by the time the app runs, so the answer
    // is there on the first frame: no flash of the question for a student who
    // answered it months ago.
    state = AsyncValue.data(_ref.read(schoolTypeStoreProvider).read());
  }

  final Ref _ref;

  Future<void> choose(SchoolType type) async {
    await _ref.read(schoolTypeStoreProvider).write(type);
    state = AsyncValue.data(type);
  }

  /// Used when a student signs out on a shared device.
  Future<void> forget() async {
    await _ref.read(schoolTypeStoreProvider).clear();
    state = const AsyncValue.data(null);
  }
}

final schoolTypeControllerProvider =
    StateNotifierProvider<SchoolTypeController, AsyncValue<SchoolType?>>((ref) {
  return SchoolTypeController(ref);
});

/// The chosen school type, or null. Screens that need it read this.
final schoolTypeProvider = Provider<SchoolType?>((ref) {
  return ref.watch(schoolTypeControllerProvider).valueOrNull;
});
