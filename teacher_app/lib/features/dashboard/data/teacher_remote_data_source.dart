import 'package:exam_night/core/supabase/supabase_providers.dart';
import 'package:exam_night/core/supabase/typed_client.dart';
import '../domain/honour_entry_row.dart';
import '../domain/roster_student.dart';
import '../domain/student_login.dart';
import '../domain/week_board_row.dart';

class TeacherRemoteDataSource {
  TeacherRemoteDataSource(this._rpc);

  final TypedRpc _rpc;

  Future<List<RosterStudent>> roster(String teacherKey) async {
    final rows = await guardServerCall(() => _rpc.call<List<dynamic>>(
          'teacher_roster',
          params: {'p_key': teacherKey},
          parse: (data) => (data as List?) ?? const [],
        ));
    return rows
        .whereType<Map>()
        .map((row) => RosterStudent.fromJson(row.cast<String, dynamic>()))
        .toList();
  }

  /// أرقام الدخول بتاعة كل الطلبة (٦ أرقام لكل واحد).
  ///
  /// دالة منفصلة عن الـroster لأن الرقم ده بيتفك تشفيره على السيرفر بمفتاح
  /// المدرّس، ومش عايزينه يتحمّل مع كل فتحة للوحة لو مش محتاجينه.
  Future<List<StudentLogin>> loginNumbers(String teacherKey) async {
    final rows = await guardServerCall(() => _rpc.call<List<dynamic>>(
          'teacher_login_numbers',
          params: {'p_token': teacherKey},
          parse: (data) => (data as List?) ?? const [],
        ));
    return rows
        .whereType<Map>()
        .map((row) => StudentLogin.fromJson(row.cast<String, dynamic>()))
        .toList();
  }

  Future<RosterStudent> addStudent({
    required String teacherKey,
    required String name,
    required int grade,
  }) async {
    final row = await guardServerCall(() => _rpc.call<Map<String, dynamic>>(
          'teacher_add_student',
          params: {'p_key': teacherKey, 'p_name': name, 'p_grade': grade},
          parse: (data) => (data as Map).cast<String, dynamic>(),
        ));
    return RosterStudent.fromJson(row);
  }

  Future<void> resetPin({
    required String teacherKey,
    required String studentId,
  }) async {
    await guardServerCall(() => _rpc.callVoid(
          'teacher_reset_pin',
          params: {'p_key': teacherKey, 'p_student_id': studentId},
        ));
  }

  Future<List<WeekBoardRow>> weekBoard(String teacherKey) async {
    final rows = await guardServerCall(() => _rpc.call<List<dynamic>>(
          'teacher_week_board',
          params: {'p_key': teacherKey},
          parse: (data) => (data as List?) ?? const [],
        ));
    return rows
        .whereType<Map>()
        .map((row) => WeekBoardRow.fromJson(row.cast<String, dynamic>()))
        .toList();
  }

  Future<List<HonourEntryRow>> honourEntries(String teacherKey) async {
    final rows = await guardServerCall(() => _rpc.call<List<dynamic>>(
          'teacher_honour_entries',
          params: {'p_key': teacherKey},
          parse: (data) => (data as List?) ?? const [],
        ));
    return rows
        .whereType<Map>()
        .map((row) => HonourEntryRow.fromJson(row.cast<String, dynamic>()))
        .toList();
  }

  Future<void> recordConsent({
    required String teacherKey,
    required String entryId,
    required String reference,
  }) async {
    await guardServerCall(() => _rpc.callVoid(
          'teacher_record_consent',
          params: {
            'p_key': teacherKey,
            'p_entry_id': entryId,
            'p_ref': reference,
          },
        ));
  }

  Future<void> reviewHonourPhoto({
    required String teacherKey,
    required String entryId,
    required bool approve,
    String? reason,
  }) async {
    await guardServerCall(() => _rpc.callVoid(
          'teacher_review_honour_photo',
          params: {
            'p_key': teacherKey,
            'p_entry_id': entryId,
            'p_approve': approve,
            'p_reason': reason,
          },
        ));
  }

  Future<void> grantHonour({
    required String teacherKey,
    required String studentId,
    required String achievement,
  }) async {
    await guardServerCall(() => _rpc.callVoid(
          'teacher_grant_honour',
          params: {
            'p_key': teacherKey,
            'p_student_id': studentId,
            'p_achievement': achievement,
          },
        ));
  }
}
