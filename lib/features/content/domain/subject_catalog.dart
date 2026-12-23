/// كل حاجة عن المادة في مكان واحد: اسمها العربي، اسمها الإنجليزي، وأيقونتها.
///
/// الأسماء دي هي المصدر الوحيد في التطبيق: مفيش شاشة بتكتب اسم مادة بنفسها.
/// المدرسة الحكومية بتقرا العربي، ومدرسة اللغات بتقرا الإنجليزي، والعربي
/// والدين بيفضلوا عربي في الحالتين لحد ما يتقال غير كده.
///
/// أسماء السيرفر (`v2.subjects.name`) بتفضل مرجع مؤقت: بتستخدم بس لمادة
/// مش موجودة هنا، عشان مادة جديدة تنزل من غير ما نلمس الكود.
library;

import 'package:flutter/material.dart';

import '../../school/domain/school_type.dart';

class SubjectEntry {
  const SubjectEntry(this.ar, this.en, this.icon, {this.arabicOnly = false});

  final String ar;
  final String en;
  final IconData icon;

  /// العربي والدين بيفضلوا عربي في أي مدرسة.
  final bool arabicOnly;
}

const Map<String, SubjectEntry> subjectCatalog = {
  'arabic': SubjectEntry('عربي', 'Arabic', Icons.menu_book_rounded,
      arabicOnly: true),
  'islamic_religion':
      SubjectEntry('تربية دينية', 'Religion', Icons.auto_stories_rounded,
          arabicOnly: true),
  'math': SubjectEntry('رياضيات', 'Math', Icons.calculate_rounded),
  'english': SubjectEntry('إنجليزي', 'English', Icons.translate_rounded),
  'science': SubjectEntry('علوم', 'Science', Icons.science_rounded),
  'social_studies':
      SubjectEntry('دراسات', 'Social Studies', Icons.public_rounded),
  'ict': SubjectEntry('كمبيوتر', 'ICT', Icons.computer_rounded),
  'art': SubjectEntry('رسم', 'Art', Icons.palette_rounded),
};

/// اسم المادة اللي الطالب بيشوفه.
///
/// [fallback] هو اسم السيرفر، وبيتستخدم للمواد اللي مش في الكتالوج بس.
String subjectName(String subjectId, SchoolType? school, {String? fallback}) {
  final entry = subjectCatalog[subjectId];
  if (entry == null) {
    final fromServer = fallback?.trim() ?? '';
    return fromServer.isEmpty ? subjectId : fromServer;
  }
  if (school == SchoolType.language && !entry.arabicOnly) return entry.en;
  return entry.ar;
}

IconData subjectIcon(String subjectId) =>
    subjectCatalog[subjectId]?.icon ?? Icons.book_rounded;
