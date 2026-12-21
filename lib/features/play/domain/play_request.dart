/// The round a student asked for: one subject, one term, one grade.
///
/// A round is never a mix. The student picks a subject (and, inside it, a term),
/// and the round holds questions from that subject only — the same way the old
/// game worked. The grade comes from the signed-in student, not from this
/// object's caller, so a round can never quietly play another grade's bank.
class PlayRequest {
  const PlayRequest({
    required this.grade,
    required this.subjectId,
    required this.term,
  });

  final int grade;
  final String subjectId;

  /// Term one or two. The picker only offers a term that has questions.
  final int term;

  PlayRequest copyWith({int? term}) => PlayRequest(
        grade: grade,
        subjectId: subjectId,
        term: term ?? this.term,
      );
}
