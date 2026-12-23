import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/honour_remote_data_source.dart';
import '../domain/honour_entry.dart';

final honourRemoteProvider = Provider<HonourRemoteDataSource>((ref) {
  return HonourRemoteDataSource(ref.watch(typedRpcProvider));
});

/// كل التكريمات السارية على السيرفر دلوقتي.
final honourBoardProvider = FutureProvider<List<HonourEntry>>((ref) async {
  final session = ref.watch(currentSessionProvider);
  if (session == null) return const [];
  return ref.watch(honourRemoteProvider).board(session.token);
});

/// تكريماتي أنا — اللي بيتكتب في الداشبورد.
final myHonourProvider = FutureProvider<List<HonourEntry>>((ref) async {
  final session = ref.watch(currentSessionProvider);
  if (session == null) return const [];
  return ref.watch(honourRemoteProvider).mine(session.token);
});

/// التكريم اللي الكارت بيعرضه: تكريمي أنا لو ليا تكريم، وإلا أول تكريم في صفي.
///
/// الاختيار ده مقصود: الطالب المكرَّم لازم يشوف اسمه هو الأول، مش يدوّر عليه
/// وسط أسماء تانية.
class HonourForCard {
  const HonourForCard({required this.mine, required this.classmates});

  final HonourEntry? mine;
  final List<HonourEntry> classmates;

  bool get isEmpty => mine == null && classmates.isEmpty;
}

final honourForCardProvider = FutureProvider<HonourForCard>((ref) async {
  final session = ref.watch(currentSessionProvider);
  if (session == null) {
    return const HonourForCard(mine: null, classmates: []);
  }
  final mine = await ref.watch(myHonourProvider.future);
  final board = await ref.watch(honourBoardProvider.future);
  return HonourForCard(
    mine: mine.isEmpty ? null : mine.first,
    classmates: board
        .where((e) => e.grade == session.grade && e.studentId != session.studentId)
        .take(3)
        .toList(),
  );
});
