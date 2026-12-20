/// The subjects each grade actually studies, and the terms the game offers.
///
/// This is the curriculum, not the content: it says which (grade, subject,
/// term) pairs are expected to exist. Whether one of them has questions yet is
/// read from the pack at run time. A pair with no questions is shown as
/// "قريبًا" instead of disappearing, so a missing bank reads as a plan, not as
/// a bug — and the day its file is loaded the questions appear and the label
/// goes away, with no code change.
///
/// The list matches the ministry books we indexed: grades one to three study
/// Arabic, English, maths and religious education; grades four to six add
/// science, social studies and ICT.
library;

import 'content_pack.dart';

/// Subjects of one grade, in the order the app shows them.
const Map<int, List<String>> curriculumSubjects = {
  1: ['arabic', 'english', 'math', 'islamic_religion'],
  2: ['arabic', 'english', 'math', 'islamic_religion'],
  3: ['arabic', 'english', 'math', 'islamic_religion'],
  4: ['arabic', 'english', 'math', 'islamic_religion', 'science',
      'social_studies', 'ict'],
  5: ['arabic', 'english', 'math', 'islamic_religion', 'science',
      'social_studies', 'ict'],
  6: ['arabic', 'english', 'math', 'islamic_religion', 'science',
      'social_studies', 'ict'],
};

/// The terms the game offers.
const List<int> curriculumTerms = [1, 2];

/// One (subject, term) of a grade, with how many questions the pack holds.
class SubjectOffering {
  const SubjectOffering({
    required this.subjectId,
    required this.subjectName,
    required this.grade,
    required this.term,
    required this.questionCount,
  });

  final String subjectId;
  final String subjectName;
  final int grade;
  final int term;
  final int questionCount;

  /// A subject we know the grade studies, with nothing to play yet.
  bool get isComingSoon => questionCount == 0;
}

/// What the grade studies, term by term, with the count the pack really holds.
///
/// A subject that is not in the curriculum for this grade is not listed at
/// all, and a subject that is listed with no questions is marked coming soon.
List<SubjectOffering> offeringsFor(ContentPack pack, int grade) {
  final subjects = curriculumSubjects[grade] ?? const <String>[];
  final names = <String, String>{
    for (final subject in pack.subjects) subject.id: subject.name,
  };
  final offerings = <SubjectOffering>[];
  for (final subjectId in subjects) {
    for (final term in curriculumTerms) {
      offerings.add(SubjectOffering(
        subjectId: subjectId,
        subjectName: names[subjectId] ?? subjectId,
        grade: grade,
        term: term,
        questionCount: pack
            .questionsFor(grade: grade, subjectId: subjectId, term: term)
            .length,
      ));
    }
  }
  return offerings;
}
