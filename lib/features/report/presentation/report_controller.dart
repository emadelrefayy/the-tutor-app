import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/report_remote_data_source.dart';
import '../domain/student_report.dart';

/// The signed-in student's performance report, from the server.
final studentReportProvider = FutureProvider<StudentReport?>((ref) async {
  final session = ref.watch(currentSessionProvider);
  if (session == null) return null;
  return ReportRemoteDataSource(ref.watch(typedRpcProvider))
      .fetch(session.token);
});
