/// رقم دخول الطالب زي ما المدرّس بيشوفه.
///
/// الرقم ده هو اللي الطالب بيكتبه مع اسمه عشان يدخل، والسيرفر بيولّده لوحده.
/// التخزين في السيرفر مشفّر بمفتاح، والدالة اللي بترجّعه للمدرّس محتاجة مفتاح
/// المدرّس — يعني مفيش طالب ولا زائر بيقدر يقرأ أرقام حد.
class StudentLogin {
  const StudentLogin({
    required this.studentId,
    required this.grade,
    required this.studentNumber,
    this.loginNo,
    this.schoolType,
  });

  final String studentId;
  final int grade;

  /// الرقم الصغير اللي جوه اللوحة (مش اللي الطالب بيكتبه).
  final int studentNumber;

  /// رقم الدخول من ٦ أرقام. بيبقى null للطالب اللي لسه ما اتولّدش له رقم،
  /// وده بيحصل بس لو الترحيل الجديد لسه ما اشتغلش على السيرفر.
  final String? loginNo;

  /// 'government' أو 'languages' — بيتحدد وقت التسجيل في التطبيق.
  final String? schoolType;

  factory StudentLogin.fromJson(Map<String, dynamic> json) => StudentLogin(
        studentId: json['student_id'] as String,
        grade: (json['grade'] as num).toInt(),
        studentNumber: (json['student_no'] as num).toInt(),
        loginNo: json['login_no'] as String?,
        schoolType: json['school_type'] as String?,
      );
}
