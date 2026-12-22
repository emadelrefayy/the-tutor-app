import 'student_balance.dart';

/// الشبكة اللي الرصيد بيمشي عليها.
///
/// الواجهة دي موجودة عشان الاختبارات تقدر تحط نسخة مزيفة مكان السيرفر،
/// وتتأكد إن التطبيق مابيرفعش أي رصيد من غير ما يقرا الأول.
abstract class BalanceRemote {
  /// كل أرصدة الطالب من السيرفر (صف لكل صف دراسي).
  Future<List<StudentBalance>> fetch(String token);

  /// يبعت رصيد صف واحد. السيرفر بيحتفظ بالأحدث ويرد بالصف اللي وقف.
  Future<StudentBalance> push({
    required String token,
    required StudentBalance balance,
  });
}
