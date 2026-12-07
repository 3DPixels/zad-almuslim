/// Lightweight serializable record representing one zekr item's daily cached state.
class SavedZekrEntry {
  /// Whether this zekr has been completed today.
  final bool isCompleted;

  /// Total repetitions credited today for this zekr.
  final int readReps;

  const SavedZekrEntry({required this.isCompleted, required this.readReps});

  /// Serializes this entry using compact JSON keys (`d` = done, `r` = read reps).
  Map<String, dynamic> toJson() => {'d': isCompleted, 'r': readReps};

  factory SavedZekrEntry.fromJson(Map<String, dynamic> json) =>
      SavedZekrEntry(isCompleted: json['d'] as bool? ?? false, readReps: json['r'] as int? ?? 0);
}
