import 'package:exam_night/features/balance/domain/student_balance.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final base = DateTime.utc(2026, 12, 18, 10);

  group('balance conflict resolution', () {
    test('the later write wins even when it is the smaller number', () {
      // The phone spent 50 on a hint at 10:05. The server still has the value
      // from 10:00, which is 50 higher.
      final local = StudentBalance(
        grade: 3,
        balance: 950,
        updatedAt: base.add(const Duration(minutes: 5)),
        revision: 4,
        dirty: true,
      );
      final server = StudentBalance(
        grade: 3,
        balance: 1000,
        updatedAt: base,
        revision: 3,
      );

      final settled = local.resolveAgainst(server);

      expect(settled.balance, 950, reason: 'hints subtract; max would undo them');
      expect(settled.dirty, isTrue, reason: 'still needs to reach the server');
    });

    test('an older local value yields to the server', () {
      final local = StudentBalance(
        grade: 3,
        balance: 1000,
        updatedAt: base,
        revision: 2,
      );
      final server = StudentBalance(
        grade: 3,
        balance: 900,
        updatedAt: base.add(const Duration(minutes: 1)),
        revision: 3,
      );

      final settled = local.resolveAgainst(server);

      expect(settled.balance, 900);
      expect(settled.dirty, isFalse);
    });

    test('the same instant is settled by revision', () {
      final local = StudentBalance(
        grade: 3,
        balance: 500,
        updatedAt: base,
        revision: 7,
        dirty: true,
      );
      final server = StudentBalance(
        grade: 3,
        balance: 400,
        updatedAt: base,
        revision: 6,
      );

      expect(local.resolveAgainst(server).balance, 500);
    });

    test('a change moves the clock and the revision together', () {
      final before = StudentBalance(grade: 1, balance: 10, updatedAt: base);
      final after = before.changeBy(-50, at: base.add(const Duration(seconds: 1)));

      expect(after.balance, -40);
      expect(after.revision, before.revision + 1);
      expect(after.updatedAt.isAfter(before.updatedAt), isTrue);
      expect(after.dirty, isTrue);
    });

    test('survives a round trip through json', () {
      final balance = StudentBalance(
        grade: 5,
        balance: 1234,
        updatedAt: base,
        revision: 9,
        dirty: true,
      );

      final restored = StudentBalance.fromJson(balance.toJson());

      expect(restored.grade, 5);
      expect(restored.balance, 1234);
      expect(restored.updatedAt, base);
      expect(restored.revision, 9);
      expect(restored.dirty, isTrue);
    });
  });
}
