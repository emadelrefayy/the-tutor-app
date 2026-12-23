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
  const SubjectEntry(this.ar, this.en, this.icon,
      {this.arabicOnly = false, this.asset});

  final String ar;
  final String en;

  /// أيقونة Material — بتستخدم لو مفيش صورة للأيقونة.
  final IconData icon;

  /// صورة الأيقونة المعتمدة (رمز بس، متوسّط في حلة مدورة). الاسم بيتكتب
  /// في الكارت جنبها، مش عليها — قرار عماد ٢٣/١٢/٢٠٢٦.
  final String? asset;

  /// العربي والدين بيفضلوا عربي في أي مدرسة.
  final bool arabicOnly;
}

const Map<String, SubjectEntry> subjectCatalog = {
  'arabic': SubjectEntry('عربي', 'Arabic', Icons.menu_book_rounded,
      arabicOnly: true, asset: 'assets/subjects/arabic.png'),
  'islamic_religion':
      SubjectEntry('تربية دينية', 'Religion', Icons.auto_stories_rounded,
          arabicOnly: true, asset: 'assets/subjects/islamic.png'),
  'math': SubjectEntry('رياضيات', 'Math', Icons.calculate_rounded,
      asset: 'assets/subjects/math.png'),
  'english': SubjectEntry('إنجليزي', 'English', Icons.translate_rounded,
      asset: 'assets/subjects/english.png'),
  'science': SubjectEntry('علوم', 'Science', Icons.science_rounded,
      asset: 'assets/subjects/science.png'),
  'social_studies': SubjectEntry('دراسات', 'Social Studies', Icons.public_rounded,
      asset: 'assets/subjects/social_studies.png'),
  'ict': SubjectEntry('كمبيوتر', 'ICT', Icons.computer_rounded,
      asset: 'assets/subjects/ict.png'),
  'art': SubjectEntry('رسم', 'Art', Icons.palette_rounded,
      asset: 'assets/subjects/art.png'),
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

/// لون كل مادة — مصدر واحد للون المادة في اللعبة.
///
/// بيستخدم في الأيقونة المؤقتة (دايرة + رمز Material) وفي أي حاجة محتاجة
/// لون المادة. نفس ألوان طقم الأيقونات القديم، عشان الشاشة متتغيّرش فجأة.
const Map<String, Color> subjectAccent = {
  'arabic': Color(0xFF0E8C8C),
  'islamic_religion': Color(0xFF1F9D55),
  'math': Color(0xFF2F6FE0),
  'english': Color(0xFF0B8FD6),
  'science': Color(0xFFD98324),
  'social_studies': Color(0xFFB5793F),
  'ict': Color(0xFF4A5B78),
  'art': Color(0xFFE4576E),
  'ladder': Color(0xFFD9A21B),
  'session': Color(0xFF2FA36B),
};

/// لون المادة، وأزرق اللعب لو المادة مش معروفة.
Color subjectColor(String subjectId) =>
    subjectAccent[subjectId] ?? const Color(0xFF3B5BDB);

IconData subjectIcon(String subjectId) =>
    subjectCatalog[subjectId]?.icon ?? Icons.book_rounded;

/// صورة أيقونة المادة، أو null لو المادة مش في الكتالوج.
String? subjectIconAsset(String subjectId) => subjectCatalog[subjectId]?.asset;
