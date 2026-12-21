import '../../../core/supabase/typed_client.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../domain/student_report.dart';

/// Reads the performance report from the server.
///
/// One call, one answer: the server counts the attempts it wrote itself, so
/// there is nothing for the phone to tally.
class ReportRemoteDataSource {
  ReportRemoteDataSource(this._rpc);

  final TypedRpc _rpc;

  Future<StudentReport?> fetch(String token) async {
    final data = await guardServerCall(() => _rpc.call<Object?>(
          'student_report',
          params: {'p_token': token},
          parse: (data) => data,
        ));
    if (data is! Map) return null;
    return StudentReport.fromJson(data.cast<String, dynamic>());
  }
}
