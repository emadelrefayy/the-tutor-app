import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/storage/key_value_store.dart';

/// الشخصية اللي الطالب اختارها تبقى صورته.
///
/// محفوظة على الجهاز بس (مش على السيرفر): دي لمسة شخصية، ومش عايزين نغيّر
/// صف في قاعدة البيانات عشان طالب غيّر صورته. لو مفيش اختيار، الشاشة بتستخدم
/// أول شخصية في البنك، فالنتايج عمرها ما تطلع من غير صورة.
const String avatarKey = 'student_avatar_v1';

class AvatarController extends StateNotifier<String?> {
  AvatarController(this._store) : super(_read(_store));

  final KeyValueStore _store;

  static String? _read(KeyValueStore store) {
    final id = store.readString(avatarKey);
    return (id == null || id.isEmpty) ? null : id;
  }

  Future<void> choose(String characterId) async {
    state = characterId;
    await _store.writeString(avatarKey, characterId);
  }
}

final avatarProvider = StateNotifierProvider<AvatarController, String?>(
  (ref) => AvatarController(ref.watch(keyValueStoreProvider)),
);
