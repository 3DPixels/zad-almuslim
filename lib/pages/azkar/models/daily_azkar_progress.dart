import 'saved_zekr_entry.dart';

/// Aggregated daily completion summary for an azkar category read from cache.
class DailyAzkarProgress {
  /// Number of zekr items completed today in this category.
  final int completedZekr;

  /// Total number of zekr items in this category.
  final int totalZekr;

  // /// Total individual repetitions completed today across all items in this category.
  // final int totalRepsRead;

  /// Ordered per-item persistence snapshots matching the category's supplications list.
  final List<SavedZekrEntry> entries;

  const DailyAzkarProgress({
    required this.completedZekr,
    required this.totalZekr,
    // required this.totalRepsRead,
    required this.entries,
  });

  // /// Normalized completion ratio (`0.0` to `1.0`) for this category today.
  // double get progress => totalZekr == 0 ? 0.0 : completedZekr / totalZekr;
}
