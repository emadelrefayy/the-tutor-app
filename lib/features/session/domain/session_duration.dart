/// مدة السيشن: مرتبطة بعدد الأسئلة، حوالي ١٥ ثانية للسؤال.
///
/// المدة دي بتتحسب مرة واحدة وقت إنشاء السيشن وبتتخزن في السيرفر،
/// والتطبيق بيقراها من هناك — مش بيحسبها بنفسه، عشان كل اللاعبين
/// يقفلوا في نفس اللحظة.
library;

class SessionDuration {
  SessionDuration._();

  /// الخيارات المتاحة لعدد الأسئلة (من ١٠ لـ ٥٠).
  static const List<int> questionChoices = [10, 15, 20, 30, 40, 50];

  /// الثواني لكل عدد أسئلة.
  static const Map<int, int> _seconds = {
    10: 180, // ٣ دقايق
    15: 240, // ٤ دقايق
    20: 300, // ٥ دقايق
    30: 480, // ٨ دقايق
    40: 600, // ١٠ دقايق
    50: 720, // ١٢ دقيقة
  };

  /// الثواني لعدد أسئلة معيّن. لو العدد مش من الخيارات، بنحسب ١٥ ثانية للسؤال
  /// ونقرّب لأقرب دقيقة — كده أي عدد جديد ليه مدة معقولة من غير ما نكسر حاجة.
  static int secondsFor(int questionCount) {
    final exact = _seconds[questionCount];
    if (exact != null) return exact;
    final rough = questionCount * 15;
    final minutes = (rough / 60).ceil();
    return minutes * 60;
  }

  /// نص جاهز للعرض: «٥ دقايق» أو «دقيقة» أو «١٢ دقيقة».
  static String labelFor(int questionCount) {
    final minutes = secondsFor(questionCount) ~/ 60;
    if (minutes == 1) return 'دقيقة';
    if (minutes == 2) return 'دقيقتين';
    if (minutes <= 10) return '$minutes دقايق';
    return '$minutes دقيقة';
  }
}
