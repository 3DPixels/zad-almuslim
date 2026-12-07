part of 'azkar_cubit.dart';

/// Immutable UI and tracking snapshot for a single zekr item in a category.
class ZekrStateItem {
  final DuaModel supplication;

  /// Required repetition count to complete this zekr once.
  final int targetCount;

  /// Remaining repetitions before this zekr is marked completed (`0` when done).
  final int currentCount;

  /// Whether the user has completed (or skipped) this zekr in the current session/day.
  final bool isCompleted;

  /// Cumulative repetitions credited to this zekr today.
  final int readReps;

  /// Temporary countdown value used when recounting an already-completed card in Single view.
  final int recountRemaining;

  const ZekrStateItem({
    required this.supplication,
    required this.targetCount,
    required this.currentCount,
    required this.isCompleted,
    required this.readReps,
    required this.recountRemaining,
  });

  /// Convenience alias indicating whether this zekr is marked as read.
  bool get isRead => isCompleted;

  /// Count displayed on the counter button in `AzkarSingle`.
  int get singleDisplayCount => isCompleted ? recountRemaining : currentCount;

  ZekrStateItem copyWith({
    int? currentCount,
    bool? isCompleted,
    int? readReps,
    int? recountRemaining,
  }) {
    return ZekrStateItem(
      supplication: supplication,
      targetCount: targetCount,
      currentCount: currentCount ?? this.currentCount,
      isCompleted: isCompleted ?? this.isCompleted,
      readReps: readReps ?? this.readReps,
      recountRemaining: recountRemaining ?? this.recountRemaining,
    );
  }
}

/// Immutable state emitted by [AzkarCubit] for the active azkar category.
class AzkarState {
  /// Full ordered list of zekr items belonging to the active category.
  final List<ZekrStateItem> items;

  /// Controls whether `AzkarList` shows completed items (`true`) or remaining items (`false`).
  final bool showReadList;

  /// Reps from zekrs completed during this visit (used for the exit SnackBar
  /// and the CompletionPage ReelText roll-up delta).
  final int sessionRepsRead;

  const AzkarState({required this.items, this.showReadList = false, this.sessionRepsRead = 0});

  /// Subset of [items] that have not been completed yet.
  List<ZekrStateItem> get unreadItems => items.where((e) => !e.isRead).toList();

  /// Subset of [items] that have already been completed.
  List<ZekrStateItem> get readItems => items.where((e) => e.isRead).toList();

  /// Total number of zekr items in this category.
  int get totalZekr => items.length;

  /// Number of zekr items currently marked completed.
  int get completedZekr => readItems.length;

  /// Normalized completion ratio (`0.0` to `1.0`) based on completed zekr items.
  double get progress => totalZekr == 0 ? 0 : completedZekr / totalZekr;

  /// Total reps for this entire azkar category (shown on CompletionPage).
  int get totalCategoryReps => items.fold(0, (sum, item) => sum + item.targetCount);

  // /// Total reps actually completed today for this category.
  // int get totalRepsRead => items.fold(0, (sum, item) => sum + item.readReps);

  AzkarState copyWith({List<ZekrStateItem>? items, bool? showReadList, int? sessionRepsRead}) {
    return AzkarState(
      items: items ?? this.items,
      showReadList: showReadList ?? this.showReadList,
      sessionRepsRead: sessionRepsRead ?? this.sessionRepsRead,
    );
  }
}
