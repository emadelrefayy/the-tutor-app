import 'student_balance.dart';

/// Balance reads and writes, offline first.
///
/// Reads never touch the network: the device always has an answer. Writes land
/// on the device and in the outbox, then [sync] settles them with the server.
abstract class BalanceRepository {
  /// The balance for one grade, or null if this device has never seen one.
  Future<StudentBalance?> localBalance(int grade);

  /// Applies a change (positive for points, negative for a hint) on the device
  /// and queues it. Returns the new local value.
  Future<StudentBalance> applyDelta(int grade, int delta);

  /// Takes the server's value when the device has none, or when the server's
  /// write is newer.
  Future<StudentBalance?> refresh(int grade, String token);

  /// Settles every queued change. Safe to call often.
  Future<void> sync(String token);
}
