import '../../content/domain/content_pack.dart';

/// صفحة واحدة من بنك الأسئلة.
///
/// البنك كله في رد واحد = ٥.٨ ميجا، وده بيفشل على نت موبايل. فالسيرفر
/// بيرجّع الصفحة دي: الأسئلة من [offset] لـ[offset]+[limit]، ومعاها [total]
/// عشان الشاشة تعرض «نزّل ٣ من ٩» بدل سبينر ما بيقولش حاجة.
class ContentPackPage {
  const ContentPackPage({
    required this.pack,
    required this.total,
    required this.offset,
    required this.limit,
    required this.hasMore,
  });

  /// الصفحة نفسها: هيدر الباكدج + أسئلتها.
  final ContentPack pack;

  /// عدد أسئلة الصف كلها على السيرفر، مش عدد اللي في الصفحة.
  final int total;
  final int offset;
  final int limit;
  final bool hasMore;
}

/// اللي المستودع محتاجه من السيرفر. موجود كواجهة عشان الاختبار يمثّل
/// السيرفر من غير شبكة.
abstract class ContentPackRemote {
  Future<int> version();

  Future<ContentPackPage?> fetchPage(
    String token,
    int grade, {
    required int offset,
    int limit,
  });

  /// النداء القديم: البنك كله في رد واحد. بيفضل موجود كخطة ب لو السيرفر
  /// لسه ما اتنفّذتش عليه دالة الصفحات.
  Future<ContentPack?> fetch(String token, int grade);
}

/// الباكدج اللي على الجهاز: البداية اللي جوه التطبيق، وبعدها اللي السيرفر
/// نشره، وبعدها آخر حاجة نزلت. مقروء دايمًا بدون نت.
abstract class ContentPackRepository {
  /// الباكدج اللي اللعبة تشتغل بيه دلوقتي، لصف واحد. ما بيرميش: بيرجع
  /// للباكدج اللي جوه التطبيق.
  ///
  /// باكدج محفوظ لصف تاني مش بيتستخدم: فيه أسئلة صف تاني.
  Future<ContentPack> current({int? grade, String? studentId});

  /// بينزّل باكدج أحدث للصف، صفحة صفحة. بيرجّع true لو الباكدج اتغير.
  ///
  /// [onProgress] بينده بعد كل صفحة نزلت بـ(اللي نزل، الإجمالي) عشان الشاشة
  /// تعرض تقدّم حقيقي.
  Future<bool> refresh(
    String token, {
    int? grade,
    String? studentId,
    void Function(int done, int total)? onProgress,
  });
}
