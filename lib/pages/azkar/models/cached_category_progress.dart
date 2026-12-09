/// Saved daily completion snapshot for an entire azkar category, read from cache.
///
/// Distinct from `ZekrItem`, which represents one individual live zekr while
/// the user is actively counting inside `AzkarPage`.
class CachedCategoryProgress {
  /// Number of zekr items completed today in this category.
  final int completedZekr;

  /// Total number of zekr items in this category.
  final int totalZekr;

  /// Ordered per-item completion flags matching the category's supplications list.
  /// Empty when no valid cache exists for today.
  final List<bool> completedFlags;

  const CachedCategoryProgress({
    required this.completedZekr,
    required this.totalZekr,
    required this.completedFlags,
  });

  /// Convenience constructor representing zero progress (no valid cache for today).
  const CachedCategoryProgress.empty(this.totalZekr)
    : completedZekr = 0,
      completedFlags = const [];
}
