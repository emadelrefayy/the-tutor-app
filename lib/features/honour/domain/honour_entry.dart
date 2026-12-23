/// تكريم واحد: الطالب، والسطر اللي المدرّس كتبه، وامتى بينتهي.
///
/// الداشبورد بيكتب التكريم في `v2.honour_entries`، واللعبة بتقراه من
/// `v2.honour_board` (لوحة الصف) و`v2.student_honour` (تكريمي أنا). قبل كده
/// اللعبة مكانت بتقرا حاجة من الاتنين خالص — فالتكريم كان بيتكتب ومحدش يشوفه.
class HonourEntry {
  const HonourEntry({
    required this.entryId,
    required this.studentId,
    required this.displayName,
    required this.grade,
    required this.achievement,
    required this.kind,
    this.earnedAt,
    this.expiresAt,
    this.photoUrl,
    this.photoStatus,
  });

  /// رقم التكريم نفسه (بييجي من `student_honour`، وبيبقى فاضي في اللوحة).
  final String entryId;
  final String studentId;
  final String displayName;
  final int grade;

  /// السطر اللي المدرّس كتبه، زي «أتقن الكسور في تحدي الأسبوع».
  final String achievement;

  /// نوع التكريم (`achievement` الافتراضي).
  final String kind;

  final DateTime? earnedAt;
  final DateTime? expiresAt;

  /// صورة التكريم لو المدرّس وافق عليها. غير كده بتبان صورة الطالب.
  final String? photoUrl;

  /// `none` / `pending` / `approved` / `rejected` / `withdrawn`.
  final String? photoStatus;

  static DateTime? _date(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value);
  }

  factory HonourEntry.fromJson(Map<String, dynamic> json) => HonourEntry(
        entryId: json['entry_id']?.toString() ?? '',
        studentId: json['student_id']?.toString() ?? '',
        displayName: json['display_name']?.toString() ?? '',
        grade: (json['grade'] as num?)?.toInt() ?? 0,
        achievement: json['achievement']?.toString() ?? '',
        kind: json['kind']?.toString() ?? 'achievement',
        earnedAt: _date(json['earned_at']),
        expiresAt: _date(json['expires_at']),
        photoUrl: json['photo_url']?.toString(),
        photoStatus: json['photo_status']?.toString(),
      );
}
