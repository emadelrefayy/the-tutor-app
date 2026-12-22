/// جدول المذاكرة اللي الطالب بيعمله بنفسه.
///
/// كل حصة = مادة + يوم + وقت + مدة. مفيش أي حاجة بتتحفظ على السيرفر: الجدول
/// على الجهاز بس، فبيشتغل أوفلاين زي ما هو، ومحدش بيشوفه غير الطالب.
library;

import 'package:flutter/material.dart';

/// مواد المدرسة اللي الطالب بيلاقيها في الجدول.
///
/// الاسم اللي بيتعرض، والأيقونة، واللون — كلهم ثابتين عشان الطفل من أولى
/// ابتدائي يتعرف على المادة من الشكل قبل ما يقرا الاسم.
enum StudySubject {
  // رياضيات الأول: هو أول مادة بيدور عليها الطفل، وبيطلع أول مربع في الشاشة
  // (فوق يمين في RTL).
  math('رياضيات', Icons.calculate, 0xFF43A047),
  arabic('عربي', Icons.menu_book, 0xFF1E88E5),
  science('علوم', Icons.science, 0xFFF4511E),
  english('إنجليزي', Icons.translate, 0xFF00897B),
  studies('دراسات', Icons.public, 0xFF6D4C41),
  religion('دين', Icons.mosque, 0xFF3949AB);

  const StudySubject(this.label, this.icon, this.color);

  final String label;

  /// أيقونة المادة: الطفل بيعرفها من الشكل قبل ما يقرا الاسم.
  final IconData icon;
  final int color;

  static StudySubject? fromName(String? name) {
    for (final s in StudySubject.values) {
      if (s.name == name) return s;
    }
    return null;
  }
}

/// أيام الأسبوع بترتيب المدرسة المصرية: السبت أول يوم، والجمعة آخر يوم.
const List<String> studyDayNames = [
  'السبت',
  'الأحد',
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
];

/// فهرس اليوم في [studyDayNames] لوقت معيّن (0 = السبت).
int studyDayIndex(DateTime when) => (when.weekday + 1) % 7;

/// حصة واحدة في الجدول.
class StudySession {
  const StudySession({
    required this.id,
    required this.subject,
    required this.day,
    required this.startMinutes,
    required this.durationMinutes,
  });

  final String id;
  final StudySubject subject;

  /// 0 = السبت … 6 = الجمعة (زي [studyDayNames]).
  final int day;

  /// بداية الحصة بالدقائق من نص الليل (٤ العصر = 960).
  final int startMinutes;

  final int durationMinutes;

  int get endMinutes => startMinutes + durationMinutes;

  Map<String, dynamic> toJson() => {
        'id': id,
        'subject': subject.name,
        'day': day,
        'start': startMinutes,
        'duration': durationMinutes,
      };

  static StudySession? fromJson(Map<String, dynamic> json) {
    final subject = StudySubject.fromName(json['subject'] as String?);
    final day = json['day'];
    final start = json['start'];
    if (subject == null || day is! int || start is! int) return null;
    if (day < 0 || day > 6 || start < 0 || start >= 24 * 60) return null;
    final duration = json['duration'] is int ? json['duration'] as int : 30;
    return StudySession(
      id: json['id'] as String? ?? '$day-$start-${subject.name}',
      subject: subject,
      day: day,
      startMinutes: start,
      durationMinutes: duration < 10 ? 30 : duration,
    );
  }
}

/// الساعة في صورة اللي الطفل بيقراه: «٤:٣٠ م».
String studyTimeText(int minutes) {
  final hour24 = minutes ~/ 60;
  final minute = minutes % 60;
  var hour = hour24 % 12;
  if (hour == 0) hour = 12;
  final suffix = hour24 < 12 ? 'ص' : 'م';
  final mm = minute.toString().padLeft(2, '0');
  return '$hour:$mm $suffix';
}
