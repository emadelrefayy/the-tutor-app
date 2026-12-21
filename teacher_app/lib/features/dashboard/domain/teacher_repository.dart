import 'honour_entry_row.dart';
import 'roster_student.dart';
import 'week_board_row.dart';

/// The teacher's side. Everything here needs the teacher key, which the server
/// stores only as a hash.
///
/// There is no delete here, on purpose: deleting rows by hand is what cost
/// fifteen students their history. Students are retired, not removed.
abstract class TeacherRepository {
  Future<TeacherRoster> roster(String teacherKey);

  /// Adds a student to a grade and returns the number the server assigned.
  Future<RosterStudent> addStudent({
    required String teacherKey,
    required String name,
    required int grade,
  });

  /// Clears a PIN so the student can set a new one on their next login.
  Future<void> resetPin({required String teacherKey, required String studentId});

  /// This week's points and attendance for every active student.
  Future<List<WeekBoardRow>> weekBoard(String teacherKey);

  /// Every honour entry, the ones waiting for a photo decision first.
  Future<List<HonourEntryRow>> honourEntries(String teacherKey);

  /// Records that a guardian allowed the photo. Nothing can be submitted before
  /// this exists.
  Future<void> recordConsent({
    required String teacherKey,
    required String entryId,
    required String reference,
  });

  /// Approves or rejects a submitted photo.
  Future<void> reviewHonourPhoto({
    required String teacherKey,
    required String entryId,
    required bool approve,
    String? reason,
  });

  /// Grants an honour entry to one student.
  Future<void> grantHonour({
    required String teacherKey,
    required String studentId,
    required String achievement,
  });
}
