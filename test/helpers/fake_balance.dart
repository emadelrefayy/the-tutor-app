import 'package:exam_night/features/balance/domain/balance_repository.dart';
import 'package:exam_night/features/balance/domain/student_balance.dart';

/// A balance with no network behind it, for tests.
///
/// The round header shows the purse, and the purse comes from the balance
/// controller, which asks the server to settle what it has queued. A test has no
/// server, so it hands the controller this instead.
class FakeBalance implements BalanceRepository {
  FakeBalance({this.value = 500});

  int value;

  @override
  Future<StudentBalance?> localBalance(int grade) async => row(grade);

  @override
  Future<StudentBalance> applyDelta(int grade, int delta) async {
    value += delta;
    return row(grade);
  }

  @override
  Future<StudentBalance?> refresh(int grade, String token) async => row(grade);

  @override
  Future<void> sync(String token) async {}

  StudentBalance row(int grade) => StudentBalance(
        grade: grade,
        balance: value,
        updatedAt: DateTime.utc(2026, 12, 20),
      );
}
