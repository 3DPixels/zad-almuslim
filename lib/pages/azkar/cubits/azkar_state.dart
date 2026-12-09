part of 'azkar_cubit.dart';

/// Immutable state emitted by [AzkarCubit] for the active azkar category.
class AzkarState extends Equatable {
  /// Full ordered list of live zekr items belonging to the active category.
  final List<ZekrItem> items;

  /// Precomputed count of completed zekr items (avoids allocating a filtered list).
  final int completedZekr;

  /// Precomputed sum of `targetCount` across all items (shown on `CompletionPage`).
  final int totalCategoryReps;

  /// Controls whether `AzkarList` shows completed items (`true`) or remaining items (`false`).
  final bool showReadList;

  /// Reps from zekrs completed during this visit (used for the exit SnackBar
  /// and the `CompletionPage` `ReelText` roll-up delta).
  final int sessionRepsRead;

  const AzkarState({
    required this.items,
    required this.completedZekr,
    required this.totalCategoryReps,
    this.showReadList = false,
    this.sessionRepsRead = 0,
  });

  /// Total number of zekr items in this category.
  int get totalZekr => items.length;

  /// Whether at least one zekr in this category is still uncompleted (O(1), zero allocations).
  bool get hasUnreadItems => completedZekr < items.length;

  /// Subset of [items] that have not been completed yet.
  List<ZekrItem> get unreadItems => items.where((e) => !e.isCompleted).toList();

  /// Subset of [items] that have already been completed.
  List<ZekrItem> get readItems => items.where((e) => e.isCompleted).toList();

  /// Returns a copy overriding only the provided fields.
  AzkarState copyWith({
    List<ZekrItem>? items,
    int? completedZekr,
    bool? showReadList,
    int? sessionRepsRead,
  }) {
    return AzkarState(
      items: items ?? this.items,
      completedZekr: completedZekr ?? this.completedZekr,
      totalCategoryReps: totalCategoryReps,
      showReadList: showReadList ?? this.showReadList,
      sessionRepsRead: sessionRepsRead ?? this.sessionRepsRead,
    );
  }

  @override
  List<Object?> get props => [
    items,
    completedZekr,
    totalCategoryReps,
    showReadList,
    sessionRepsRead,
  ];
}
