/// One honour entry, as the teacher sees it.
///
/// The two gates are visible here as two separate facts: [hasConsent] is the
/// guardian's permission, and [photoStatus] is the teacher's own decision. A
/// photo can only be submitted when the first is true, and only shows on the
/// board when the second says approved.
class HonourEntryRow {
  const HonourEntryRow({
    required this.entryId,
    required this.studentId,
    required this.displayName,
    required this.grade,
    required this.achievement,
    required this.photoStatus,
    required this.hasConsent,
    this.photoSubmittedAt,
    this.rejectReason,
  });

  final String entryId;
  final String studentId;
  final String displayName;
  final int grade;
  final String achievement;

  /// none, pending, approved, rejected or withdrawn.
  final String photoStatus;
  final bool hasConsent;
  final DateTime? photoSubmittedAt;
  final String? rejectReason;

  bool get awaitingReview => photoStatus == 'pending';

  factory HonourEntryRow.fromJson(Map<String, dynamic> json) => HonourEntryRow(
        entryId: json['entry_id'] as String? ?? '',
        studentId: json['student_id'] as String? ?? '',
        displayName: json['display_name'] as String? ?? '',
        grade: (json['grade'] as num?)?.toInt() ?? 0,
        achievement: json['achievement'] as String? ?? '',
        photoStatus: json['photo_status'] as String? ?? 'none',
        hasConsent: json['consent_at'] != null,
        photoSubmittedAt: DateTime.tryParse(
            json['photo_submitted_at'] as String? ?? ''),
        rejectReason: json['photo_reject_reason'] as String?,
      );
}
