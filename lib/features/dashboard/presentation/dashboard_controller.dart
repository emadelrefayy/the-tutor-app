import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../domain/honour_entry_row.dart';
import '../domain/roster_student.dart';
import '../domain/week_board_row.dart';

/// The key the dashboard is open with, so the other tabs can read the lists
/// that need it. Null until a key works: a wrong key must not put three error
/// cards on screen, it must keep the dashboard on its key field.
final teacherKeyProvider = StateProvider<String?>((ref) => null);

/// The teacher key is kept on his device only, never in the app bundle.
class DashboardController extends StateNotifier<AsyncValue<TeacherRoster?>> {
  DashboardController(this._ref) : super(const AsyncValue.data(null)) {
    final saved = _ref.read(keyValueStoreProvider).readString(_keyStorage);
    key = saved;
    if (saved != null && saved.isNotEmpty) {
      _ref.read(teacherKeyProvider.notifier).state = saved;
    }
  }

  static const String _keyStorage = 'teacher_key.v1';

  final Ref _ref;
  String? key;

  Future<void> open(String teacherKey) async {
    key = teacherKey.trim();
    state = const AsyncValue.loading();
    try {
      final roster = await _ref.read(teacherRepositoryProvider).roster(key!);
      await _ref.read(keyValueStoreProvider).writeString(_keyStorage, key!);
      _ref.read(teacherKeyProvider.notifier).state = key;
      state = AsyncValue.data(roster);
    } catch (error, stack) {
      // A key that does not work is not remembered, and it does not open the
      // other tabs either.
      _ref.read(teacherKeyProvider.notifier).state = null;
      state = AsyncValue.error(error, stack);
    }
  }

  Future<void> addStudent({required String name, required int grade}) async {
    if (key == null) return;
    await _ref
        .read(teacherRepositoryProvider)
        .addStudent(teacherKey: key!, name: name, grade: grade);
    await open(key!);
  }

  Future<void> resetPin(String studentId) async {
    if (key == null) return;
    await _ref
        .read(teacherRepositoryProvider)
        .resetPin(teacherKey: key!, studentId: studentId);
    await open(key!);
  }
}

final dashboardControllerProvider = StateNotifierProvider<DashboardController,
    AsyncValue<TeacherRoster?>>((ref) {
  return DashboardController(ref);
});

/// This week's points and attendance for every student.
final teacherWeekBoardProvider =
    FutureProvider.autoDispose<List<WeekBoardRow>>((ref) async {
  final key = ref.watch(teacherKeyProvider);
  if (key == null || key.isEmpty) return const [];
  return ref.watch(teacherRepositoryProvider).weekBoard(key);
});

/// Every honour entry, the ones waiting for a photo decision first.
final teacherHonourEntriesProvider =
    FutureProvider.autoDispose<List<HonourEntryRow>>((ref) async {
  final key = ref.watch(teacherKeyProvider);
  if (key == null || key.isEmpty) return const [];
  return ref.watch(teacherRepositoryProvider).honourEntries(key);
});
