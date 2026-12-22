// السؤال اللي فيه خيارين صح رياضيًا (شكل مختصر وشكل غير مختصر): الاتنين
// بيتحسبوا صح، والخيار الأساسي بيفضل زي ما هو. القايمة بتيجي من السيرفر.

import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('الخيار الأساسي والشكل المتكافئ الاتنين صح', () {
    const q = Question(
      id: 'q1',
      subjectId: 'math',
      grade: 4,
      unit: '',
      lesson: '',
      difficulty: 1,
      prompt: '2 + 2 + 3/5 + 3/5 =',
      options: ['٦ ١/٥', '٤ ٦/٥', '٥ ١/٥', '٤ ١/٥'],
      correctIndex: 2,
      acceptedIndices: [1, 2],
    );

    expect(q.acceptsOption(2), isTrue);
    expect(q.acceptsOption(1), isTrue);
    expect(q.acceptsOption(0), isFalse);
    expect(q.acceptsOption(3), isFalse);
  });

  test('من غير قايمة، الصح هو الخيار الأساسي بس', () {
    const q = Question(
      id: 'q2',
      subjectId: 'math',
      grade: 4,
      unit: '',
      lesson: '',
      difficulty: 1,
      prompt: 'p',
      options: ['a', 'b'],
      correctIndex: 0,
    );

    expect(q.acceptsOption(0), isTrue);
    expect(q.acceptsOption(1), isFalse);
  });

  test('العمود بيوصل من الـJSON وبيرجع في toJson', () {
    final q = Question.fromJson(const {
      'id': 'q3',
      'subject_id': 'math',
      'grade': 4,
      'unit': '',
      'lesson': '',
      'term': 1,
      'difficulty': 1,
      'prompt': 'p',
      'options': ['a', 'b', 'c'],
      'correct_index': 0,
      'accepted_indices': [0, 2],
      'kind': 'choice',
      'accepted_answers': <Object?>[],
      'explanation': '',
      'lang': 'ar',
    });

    expect(q.acceptedIndices, [0, 2]);
    expect(q.acceptsOption(2), isTrue);
    expect(q.toJson()['accepted_indices'], [0, 2]);
  });

  test('سؤال قديم من غير العمود مش بيقع', () {
    final q = Question.fromJson(const {
      'id': 'q4',
      'subject_id': 'math',
      'grade': 4,
      'unit': '',
      'lesson': '',
      'term': 1,
      'difficulty': 1,
      'prompt': 'p',
      'options': ['a', 'b'],
      'correct_index': 1,
      'kind': 'choice',
      'accepted_answers': <Object?>[],
      'explanation': '',
      'lang': 'ar',
    });

    expect(q.acceptedIndices, isEmpty);
    expect(q.acceptsOption(1), isTrue);
    expect(q.acceptsOption(0), isFalse);
  });
}
