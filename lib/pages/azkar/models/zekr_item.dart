import 'package:equatable/equatable.dart';
import 'package:project_azkar/data/models/dua_model.dart';

/// Live tracking state for a single zekr inside an active `AzkarPage` session.
///
/// Distinct from `CachedCategoryProgress`, which holds a whole category's
/// saved daily completion snapshot read from disk.
class ZekrItem extends Equatable {
  /// Stable 0-based position of this item inside `AzkarState.items`.
  final int index;

  /// Underlying static supplication content (text, source, benefit, reps).
  final DuaModel supplication;

  /// Required repetition count to complete this zekr once (always >= 1).
  final int targetCount;

  /// Remaining repetitions before this zekr is marked completed (`0` when done).
  final int currentCount;

  /// Whether the user has completed (or skipped) this zekr in the current session/day.
  final bool isCompleted;

  /// Temporary countdown value used when recounting an already-completed card in Single view.
  final int recountRemaining;

  const ZekrItem({
    required this.index,
    required this.supplication,
    required this.targetCount,
    required this.currentCount,
    required this.isCompleted,
    required this.recountRemaining,
  });

  /// Count displayed on the central counter button in `AzkarSingle`.
  int get singleDisplayCount => isCompleted ? recountRemaining : currentCount;

  /// Whether this item has progress that can be reverted via Undo.
  bool get canUndo => isCompleted || currentCount != targetCount;

  /// Returns a copy with only the provided tracking fields updated.
  ZekrItem copyWith({
    int? currentCount,
    bool? isCompleted,
    int? recountRemaining,
  }) {
    return ZekrItem(
      index: index,
      supplication: supplication,
      targetCount: targetCount,
      currentCount: currentCount ?? this.currentCount,
      isCompleted: isCompleted ?? this.isCompleted,
      recountRemaining: recountRemaining ?? this.recountRemaining,
    );
  }

  @override
  List<Object?> get props => [
    index,
    supplication,
    targetCount,
    currentCount,
    isCompleted,
    recountRemaining,
  ];
}
