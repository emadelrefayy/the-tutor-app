/// A student's balance in one grade.
///
/// The device is the working copy and the server is the backup, so this model
/// carries the information both sides need to settle a conflict the same way:
/// [updatedAt] is the moment the value changed on the device that changed it,
/// and [revision] breaks ties when two devices wrote within the same instant.
///
/// Resolution is last-write-wins, never "the larger number wins". Hints take
/// money away, so the larger number is not the newer one.
class StudentBalance {
  const StudentBalance({
    required this.grade,
    required this.balance,
    required this.updatedAt,
    this.revision = 0,
    this.dirty = false,
  });

  final int grade;
  final int balance;
  final DateTime updatedAt;
  final int revision;

  /// True while the local value has not reached the server yet.
  final bool dirty;

  StudentBalance copyWith({
    int? balance,
    DateTime? updatedAt,
    int? revision,
    bool? dirty,
  }) {
    return StudentBalance(
      grade: grade,
      balance: balance ?? this.balance,
      updatedAt: updatedAt ?? this.updatedAt,
      revision: revision ?? this.revision,
      dirty: dirty ?? this.dirty,
    );
  }

  /// Applies a change made on this device: value, clock and revision move
  /// together, and the row is marked dirty until it syncs.
  StudentBalance changeBy(int delta, {DateTime? at}) {
    return copyWith(
      balance: balance + delta,
      updatedAt: at ?? DateTime.now().toUtc(),
      revision: revision + 1,
      dirty: true,
    );
  }

  /// Settles a conflict against the server's row.
  ///
  /// The later write wins. If this device's write is later, keep the local
  /// value and leave it dirty so it is sent again; otherwise adopt the server
  /// value and clear the dirty flag.
  StudentBalance resolveAgainst(StudentBalance server) {
    final localWins = updatedAt.isAfter(server.updatedAt) ||
        (updatedAt.isAtSameMomentAs(server.updatedAt) &&
            revision >= server.revision);
    if (localWins) return this;
    return server.copyWith(dirty: false);
  }

  factory StudentBalance.fromJson(Map<String, dynamic> json) {
    return StudentBalance(
      grade: (json['grade'] as num).toInt(),
      balance: (json['balance'] as num).toInt(),
      updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      revision: (json['revision'] as num?)?.toInt() ?? 0,
      dirty: json['dirty'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'grade': grade,
        'balance': balance,
        'updated_at': updatedAt.toIso8601String(),
        'revision': revision,
        'dirty': dirty,
      };
}
