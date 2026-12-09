import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:project_azkar/data/models/dua_model.dart';
import 'package:project_azkar/utils/enums.dart';

import '../../../services/azkar_cache_service.dart';
import '../models/zekr_item.dart';

// Re-export ZekrItem because it is part of AzkarState's public API.
export '../models/zekr_item.dart';

part 'azkar_state.dart';

/// Manages counting, skipping, undoing, filtering, and persistence for one azkar category.
class AzkarCubit extends Cubit<AzkarState> {
  /// Category time slot represented by this cubit instance.
  final DuaTime duaTime;

  /// Creates an [AzkarCubit] hydrated with any matching saved progress for [duaTime].
  AzkarCubit({required List<DuaModel> initialSupplications, required this.duaTime})
    : super(_hydrateInitialState(initialSupplications, duaTime));

  /// Emits [newState] only if this cubit has not already been closed.
  void _safeEmit(AzkarState newState) {
    if (!isClosed) emit(newState);
  }

  /// Builds the initial [AzkarState] from cached daily progress when available.
  static AzkarState _hydrateInitialState(List<DuaModel> supplications, DuaTime duaTime) {
    final saved = AzkarCacheService.getDailyProgress(duaTime, supplications.length);
    final hasCache = saved.completedFlags.isNotEmpty;

    var completedCount = 0;
    var totalReps = 0;

    final items = List<ZekrItem>.generate(supplications.length, (i) {
      final dua = supplications[i];
      // Clamp to at least 1 so a malformed 0-rep entry can never get stuck unread.
      final targetCount = dua.reps < 1 ? 1 : dua.reps;
      final isCompleted = hasCache && saved.completedFlags[i];

      totalReps += targetCount;
      if (isCompleted) completedCount++;

      return ZekrItem(
        index: i,
        supplication: dua,
        targetCount: targetCount,
        // Uncompleted zekrs always start fresh at full count.
        currentCount: isCompleted ? 0 : targetCount,
        isCompleted: isCompleted,
        recountRemaining: targetCount,
      );
    });

    return AzkarState(
      items: items,
      completedZekr: completedCount,
      totalCategoryReps: totalReps,
    );
  }

  /// Checks whether [index] is within bounds of [AzkarState.items].
  bool _isValidIndex(int index) => index >= 0 && index < state.items.length;

  /// Persists daily completion flags (for morning/night only) and updates the lifetime total.
  ///
  /// Invoked before emitting state so the write-through store reflects the new totals
  /// synchronously before listeners navigate to `CompletionPage` or pop back to Home.
  void _persist(List<ZekrItem> items, {int lifetimeDelta = 0}) {
    if (duaTime.canPersistDaily) {
      final flags = items.map((e) => e.isCompleted).toList();
      AzkarCacheService.cacheDailyProgress(duaTime: duaTime, completedFlags: flags);
    }

    if (lifetimeDelta != 0) {
      AzkarCacheService.addToLifetimeAzkarCount(lifetimeDelta);
    }
  }

  /// Replaces the item at [index], optionally persisting changes, then emits updated state.
  void _applyItemUpdate(
    int index,
    ZekrItem updated, {
    bool persist = false,
    int lifetimeDelta = 0,
  }) {
    if (isClosed) return;
    final previous = state.items[index];
    final completedDelta = (updated.isCompleted ? 1 : 0) - (previous.isCompleted ? 1 : 0);

    final updatedItems = List<ZekrItem>.of(state.items);
    updatedItems[index] = updated;

    if (persist || lifetimeDelta != 0) {
      _persist(updatedItems, lifetimeDelta: lifetimeDelta);
    }

    _safeEmit(
      state.copyWith(
        items: updatedItems,
        completedZekr: state.completedZekr + completedDelta,
        sessionRepsRead: state.sessionRepsRead + lifetimeDelta,
      ),
    );
  }

  /// Decrements an uncompleted [item] by 1 tap and marks it completed when it reaches 0.
  ZekrItem _decrementUnreadItem(ZekrItem item, {required int completedRecountValue}) {
    final nextCount = (item.currentCount - 1).clamp(0, item.targetCount);
    final done = nextCount == 0;
    return item.copyWith(
      currentCount: nextCount,
      isCompleted: done,
      recountRemaining: done ? completedRecountValue : item.recountRemaining,
    );
  }

  // --- Public Actions ---

  /// Marks the unread zekr at [index] as completed immediately and credits its full target reps.
  void skipZekr(int index) {
    if (!_isValidIndex(index)) return;
    final item = state.items[index];
    if (item.isCompleted) return;

    _applyItemUpdate(
      index,
      item.copyWith(currentCount: 0, isCompleted: true, recountRemaining: item.targetCount),
      persist: true,
      lifetimeDelta: item.targetCount,
    );
  }

  /// Decrements the unread zekr at [index] by 1 tap in List view, persisting once it hits 0.
  void decrementCount(int index) {
    if (!_isValidIndex(index)) return;
    final item = state.items[index];
    if (item.isCompleted || item.currentCount <= 0) return;

    final updated = _decrementUnreadItem(item, completedRecountValue: item.targetCount);
    final completedReps = updated.isCompleted ? item.targetCount : 0;

    // Only persist and credit lifetime reps once the entire zekr is completed.
    _applyItemUpdate(
      index,
      updated,
      persist: updated.isCompleted,
      lifetimeDelta: completedReps,
    );
  }

  /// Decrements the card at [index] in Single view, or cycles `recountRemaining` if already done.
  ///
  /// When [willAutoAdvance] is `false` (e.g., last card), hitting 0 resets `recountRemaining`
  /// to `targetCount` immediately so the counter never stays stuck at 0.
  /// Returns `true` when the counter reaches `0` (either completing or finishing a recount).
  bool decrementSingleCount(int index, {bool willAutoAdvance = true}) {
    if (!_isValidIndex(index)) return false;
    final item = state.items[index];

    if (!item.isCompleted) {
      final updated = _decrementUnreadItem(
        item,
        completedRecountValue: willAutoAdvance ? 0 : item.targetCount,
      );
      final completedReps = updated.isCompleted ? item.targetCount : 0;
      _applyItemUpdate(
        index,
        updated,
        persist: updated.isCompleted,
        lifetimeDelta: completedReps,
      );
      return updated.isCompleted;
    }

    // Already completed: allow recounting in Single view without adding extra lifetime reps.
    final base = item.recountRemaining == 0 ? item.targetCount : item.recountRemaining;
    final nextRecount = (base - 1).clamp(0, item.targetCount);
    final hitZero = nextRecount == 0;
    final effectiveRecount = (hitZero && !willAutoAdvance) ? item.targetCount : nextRecount;

    _applyItemUpdate(index, item.copyWith(recountRemaining: effectiveRecount));
    return hitZero;
  }

  /// Resets the temporary recount counter on a completed card at [index] after leaving it.
  void resetRecount(int index) {
    if (!_isValidIndex(index)) return;
    final item = state.items[index];
    if (!item.isCompleted || item.recountRemaining == item.targetCount) return;

    _applyItemUpdate(index, item.copyWith(recountRemaining: item.targetCount));
  }

  /// Reverts the zekr at [index] back to unread at full count while preserving lifetime reps.
  void undoCount(int index) {
    if (!_isValidIndex(index)) return;
    final item = state.items[index];
    if (!item.canUndo) return;

    // Persist the uncompleted status in daily progress; lifetime total stays untouched.
    _applyItemUpdate(
      index,
      item.copyWith(
        currentCount: item.targetCount,
        isCompleted: false,
        recountRemaining: item.targetCount,
      ),
      persist: true,
    );
  }

  /// Moves all completed items back to the remaining list while keeping lifetime reps
  /// and leaving any partially-tapped unread items untouched.
  void restoreAllRead() {
    if (isClosed || state.completedZekr == 0) return;

    final updatedItems = state.items.map((item) {
      if (!item.isCompleted) return item;
      return item.copyWith(
        currentCount: item.targetCount,
        isCompleted: false,
        recountRemaining: item.targetCount,
      );
    }).toList();

    _persist(updatedItems);
    _safeEmit(state.copyWith(items: updatedItems, completedZekr: 0, showReadList: false));
  }

  /// Toggles `AzkarList` between remaining items (`false`) and completed items (`true`).
  void toggleList(bool showRead) {
    if (state.showReadList == showRead) return;
    _safeEmit(state.copyWith(showReadList: showRead));
  }
}
