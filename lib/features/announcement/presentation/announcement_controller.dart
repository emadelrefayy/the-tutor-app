import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../data/announcement_remote_data_source.dart';
import '../domain/announcement.dart';

/// الإعلان الحالي: من السيرفر، ولو النت قطع بيظهر آخر إعلان محفوظ.
final announcementProvider = FutureProvider<Announcement?>((ref) async {
  final store = ref.watch(announcementStoreProvider);
  try {
    final fresh =
        await AnnouncementRemoteDataSource(ref.watch(typedRpcProvider)).fetch();
    if (fresh != null) {
      await store.write(fresh);
      return fresh;
    }
    return store.read();
  } catch (_) {
    // أوفلاين: آخر إعلان وصل بيفضل معروض.
    return store.read();
  }
});
