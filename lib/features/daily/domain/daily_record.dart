/// How one day's challenge went: the best result and how many times it was
/// played. The old game kept exactly these two numbers per day on the device.
class DailyRecord {
  const DailyRecord(
      {required this.day, required this.best, required this.plays});

  /// The game day, as `yyyy-mm-dd`.
  final String day;
  final int best;
  final int plays;

  DailyRecord played(int points) => DailyRecord(
        day: day,
        best: points > best ? points : best,
        plays: plays + 1,
      );

  Map<String, dynamic> toJson() => {'best': best, 'plays': plays};

  factory DailyRecord.fromJson(String day, Map<String, dynamic> json) =>
      DailyRecord(
        day: day,
        best: (json['best'] as num?)?.toInt() ?? 0,
        plays: (json['plays'] as num?)?.toInt() ?? 0,
      );
}
