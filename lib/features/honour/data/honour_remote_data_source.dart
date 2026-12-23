import '../../../core/supabase/supabase_providers.dart';
import '../../../core/supabase/typed_client.dart';
import '../domain/honour_entry.dart';

/// قراءة التكريم من السيرفر.
///
/// دالتين، زي ما الداتابيز معرّفة: واحدة للوحة (كل المكرَّمين لسه ساريين)،
/// وواحدة لتكريمي أنا (بترجّع كمان صورة مستنية موافقة المدرّس).
class HonourRemoteDataSource {
  HonourRemoteDataSource(this._rpc);

  final TypedRpc _rpc;

  /// كل التكريمات السارية. السيرفر نفسه بيشيل المنتهي والمسحوب والمتقاعد.
  Future<List<HonourEntry>> board(String token) async {
    final rows = await guardServerCall(() => _rpc.call<List<dynamic>>(
          'honour_board',
          params: {'p_token': token},
          parse: (data) => (data as List?) ?? const [],
        ));
    return [
      for (final row in rows)
        if (row is Map) HonourEntry.fromJson(row.cast<String, dynamic>()),
    ];
  }

  /// تكريماتي أنا، الأحدث الأول.
  Future<List<HonourEntry>> mine(String token) async {
    final rows = await guardServerCall(() => _rpc.call<List<dynamic>>(
          'student_honour',
          params: {'p_token': token},
          parse: (data) => (data as List?) ?? const [],
        ));
    return [
      for (final row in rows)
        if (row is Map) HonourEntry.fromJson(row.cast<String, dynamic>()),
    ];
  }
}
