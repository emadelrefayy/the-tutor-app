/// بيانات الحساب اللي بتظهر للطالب في «أنا».
///
/// المصدر `my_account(token)`: بيرجّع رقم اللعبة مفكوك من التشفير لصاحب
/// الحساب بس، مع الاسم والصف ونوع المدرسة.
class StudentAccount {
  const StudentAccount({
    required this.displayName,
    required this.grade,
    this.loginNo,
    this.schoolType,
  });

  final String displayName;
  final int grade;
  final String? loginNo;
  final String? schoolType;

  /// 'لغات' أو 'حكومة' — الوصف اللي بيتكتب في «أنا».
  String get schoolTypeLabel => switch (schoolType) {
        'languages' => 'لغات',
        'government' => 'حكومة',
        _ => 'لسه ما اتحددش',
      };

  factory StudentAccount.fromJson(Map<String, dynamic> json) => StudentAccount(
        displayName: json['display_name'] as String? ?? '',
        grade: (json['grade'] as num?)?.toInt() ?? 1,
        loginNo: json['login_no'] as String?,
        schoolType: json['school_type'] as String?,
      );
}
