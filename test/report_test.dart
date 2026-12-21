import 'package:exam_night/features/report/domain/student_report.dart';
import 'package:exam_night/features/report/presentation/report_screen.dart';
import 'package:flutter_test/flutter_test.dart';

const _json = {
  'overall': {
    'answered': 40,
    'correct': 30,
    'accuracy': 75,
    'points': 380,
    'days': 6,
    'hints_free': 4,
    'hints_paid': 2,
  },
  'subjects': [
    {'subject_id': 'arabic', 'answered': 25, 'correct': 20, 'accuracy': 80},
    {'subject_id': 'math', 'answered': 15, 'correct': 10, 'accuracy': 67},
  ],
  'lessons': [
    {'subject_id': 'math', 'unit': '1', 'lesson': 'الكسور', 'wrong': 3},
  ],
};

void main() {
  test('the report reads what the server sent, and adds nothing up', () {
    final report = StudentReport.fromJson(Map<String, dynamic>.from(_json));

    expect(report.answered, 40);
    expect(report.correct, 30);
    expect(report.accuracy, 75);
    expect(report.points, 380);
    expect(report.hintsFree, 4);
    expect(report.hintsPaid, 2);
    expect(report.subjects.length, 2);
    expect(report.subjects.first.subjectId, 'arabic');
    expect(report.lessons.single.lesson, 'الكسور');
    expect(report.isEmpty, isFalse);
  });

  test('an empty answer from the server is an empty report, not a crash', () {
    final report = StudentReport.fromJson(const {});
    expect(report.isEmpty, isTrue);
    expect(report.subjects, isEmpty);
    expect(report.lessons, isEmpty);
  });

  test('the parent message carries the numbers and the lessons', () {
    final text = parentReportText(StudentReport.fromJson(Map<String, dynamic>.from(_json)));
    expect(text, contains('75%'));
    expect(text, contains('380'));
    expect(text, contains('الكسور'));
  });
}
